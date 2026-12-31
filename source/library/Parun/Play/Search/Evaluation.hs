{-# LANGUAGE Safe #-}

-- | How the search bot (Parun.Play.Search) scores a result or a position it
-- cuts a playout off at.
module Parun.Play.Search.Evaluation where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Engine.Cost as Engine.Cost
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Features as Features
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ManaOption as ManaOption
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Weights as Weights

-- | A cut-off playout's position for `pid`: 'evaluate' squashed to its
-- expected result, 'won' times tanh (evaluate / 'won'), the logistic win
-- probability `parun fit` assumes ('Parun.Play.Fit.weighted'), held strictly
-- short of a win or a loss.
cut :: Weights.Weights -> PlayerId.PlayerId -> GameState.GameState -> Integer
cut weights pid gs =
  let squashed :: Integer
      squashed = round (Integer.toDouble won * tanh (Integer.toDouble (evaluate weights pid gs) / Integer.toDouble won))
   in max (1 - won) (min (won - 1) squashed)

-- | A result for `pid`.
score :: PlayerId.PlayerId -> Result.Result -> Integer
score pid result = case result of
  Result.Won winners | Foldable.elem pid winners -> won
  Result.Drawn -> 0
  _ -> negate won

-- | A win's score, above any cut-off playout's.
won :: Integer
won = 1000

-- | A position for `pid`: their 'features' weighted by `Weights.ours`, less
-- the highest of every other player's weighted by `Weights.theirs`.
evaluate :: Weights.Weights -> PlayerId.PlayerId -> GameState.GameState -> Integer
evaluate weights pid gs =
  let position = featuresOfAll gs
      weighed side player = dot (side weights) (Map.findWithDefault none player position)
      none = Features.MkFeatures 0 0 0 0 0 0 0
   in weighed Weights.ours pid
        - maybe
          0
          Foldable.maximum
          ( NonEmpty.nonEmpty
              (fmap (weighed Weights.theirs) (filter (\other -> other /= pid) (Map.keys position)))
          )

-- | Every player's 'features' in `played` as it stands once this turn's effects
-- end (CR 514.2), the board projected once: an effect lasting the turn
-- scores only by what it did while it lasted. Parun.SearchChoicesSpec's
-- Llanowar Behemoth is the proof.
featuresOfAll :: GameState.GameState -> Map.Map PlayerId.PlayerId Features.Features
featuresOfAll played =
  let gs = Expiry.dropAtCleanupIf (not (PlayerEffect.turnEffectsLast played)) played
      board = Projection.projectAll gs
      grants = Projection.View.controlGrants gs
   in Map.mapWithKey (\pid _ -> features board grants pid gs) (GameState.players gs)

-- | The weighted sum of a player's features.
dot :: Features.Features -> Features.Features -> Integer
dot weight count =
  Foldable.sum (fmap (\(_, field) -> field weight * field count) featureFields)

-- | Every feature, named as Parun.Codec.Features names it, in the order of
-- Features.MkFeatures's fields.
featureFields :: [(Text.Text, Features.Features -> Integer)]
featureFields =
  [ (Text.pack "life", Features.life),
    (Text.pack "hand", Features.hand),
    (Text.pack "power", Features.power),
    (Text.pack "toughness", Features.toughness),
    (Text.pack "lands", Features.lands),
    (Text.pack "permanents", Features.permanents),
    (Text.pack "manaSources", Features.manaSources)
  ]

-- | `pid`'s generic features, from the board projected and the control
-- grants of `gs`: what every player may see or count (CR 400.2, 402.3), and
-- no effect's identity.
features :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.View.ControlGrant] -> PlayerId.PlayerId -> GameState.GameState -> Features.Features
features board grants pid gs =
  let controlled = do
        (oid, characteristics) <- Map.toList board
        Monad.guard (Projection.View.controllerOfGiven grants oid gs == Just pid)
        pure characteristics
      typed cardType = filter (Set.member cardType . ProjectedCharacteristics.cardTypes) controlled
      total stat = Foldable.sum (fmap (max 0 . Maybe.fromMaybe 0 . stat) (typed CardType.Creature))
   in Features.MkFeatures
        { Features.life = maybe 0 Player.life (Map.lookup pid (GameState.players gs)),
          Features.hand = toInteger (Foldable.length (Map.findWithDefault mempty pid (GameState.hand gs))),
          Features.power = total ProjectedCharacteristics.power,
          Features.toughness = total ProjectedCharacteristics.toughness,
          Features.lands = toInteger (Foldable.length (typed CardType.Land)),
          Features.permanents = toInteger (Foldable.length controlled),
          Features.manaSources = toInteger (Foldable.length (manaSourcesFor board grants pid gs))
        }

-- | The nonland permanents of the projected `board` giving `pid` mana turn
-- after turn: each they control with a mana ability (CR 605.1a) costing nothing
-- but tapping, untapping and mana, and adding more mana than it costs, so no
-- Lotus Petal and no Mana Cylix; and each with a triggered mana ability (CR
-- 605.1b), such as Wild Growth, that is attached to a permanent they control,
-- or that they control where it is attached to none. One tapped counts.
-- Parun.SearchRolloutSpec's mana sources are the proof.
manaSourcesFor :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.View.ControlGrant] -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
manaSourcesFor board grants pid gs = do
  (oid, characteristics) <- Map.toList board
  Monad.guard (Set.notMember CardType.Land (ProjectedCharacteristics.cardTypes characteristics))
  let holds object = Projection.View.controllerOfGiven grants object gs == Just pid
      gains option =
        let cost = ManaOption.cost option
         in Foldable.all Engine.Cost.turnsOnly (Cost.components cost)
              && Foldable.any (\mana -> toInteger (Foldable.length (Production.yieldUnits option)) > Quantity.manaCostValue mana) (Cost.mana cost)
      taps = holds oid && Foldable.any ManaAbility.isManaAbility (ProjectedCharacteristics.activatedAbilities characteristics) && Foldable.any gains (Production.manaOptionsOfGiven board oid gs)
      triggers = Foldable.any ManaAbility.mayBeTriggeredManaAbility (ProjectedCharacteristics.triggeredAbilities characteristics) && holds (Maybe.fromMaybe oid (Engine.Game.hostOf oid gs))
  Monad.guard (taps || triggers)
  pure oid
