{-# LANGUAGE Safe #-}

-- Costs as Oracle text prints them: mana symbols (CR 107.4), mana costs (CR
-- 202.1) and the costs of activated abilities and keywords (CR 118, CR 602.1).
module Parun.Oracle.Cost where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Face as Face
import qualified Parun.Oracle.Filter as Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Behold as Behold
import qualified Parun.Types.BlightCost as BlightCost
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CardsFromHand as CardsFromHand
import qualified Parun.Types.ChosenCounters as ChosenCounters
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ComputedLife as ComputedLife
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.CountersOnPayer as CountersOnPayer
import qualified Parun.Types.CountersOnThis as CountersOnThis
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.ExilePermanents as ExilePermanents
import qualified Parun.Types.ExileTopFromGraveyard as ExileTopFromGraveyard
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.HybridPhyrexian as HybridPhyrexian
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaCostSource as ManaCostSource
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.Types.MoveThisFrom as MoveThisFrom
import qualified Parun.Types.MoveTopOfLibrary as MoveTopOfLibrary
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.PlayerCostAction as PlayerCostAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayersActCost as PlayersActCost
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ReturnPermanents as ReturnPermanents
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SourceQuality as SourceQuality
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.VanillaCreatureToken as VanillaCreatureToken
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone

-- | A mana symbol in braces (CR 107.4).
symbol :: ManaSymbol.ManaSymbol -> Text.Text
symbol s = braced $ case s of
  ManaSymbol.Generic n -> Text.pack (show n)
  ManaSymbol.OfType t -> manaType t
  ManaSymbol.Hybrid h -> manaType (Hybrid.left h) <> Text.pack "/" <> manaType (Hybrid.right h)
  ManaSymbol.MonocoloredHybrid t -> Text.pack "2/" <> manaType t
  ManaSymbol.Phyrexian t -> manaType t <> Text.pack "/P"
  ManaSymbol.HybridPhyrexian h -> color (HybridPhyrexian.left h) <> Text.pack "/" <> color (HybridPhyrexian.right h) <> Text.pack "/P"
  ManaSymbol.FromSource quality -> Text.pack $ case quality of
    SourceQuality.Snow -> "S"
    SourceQuality.Legendary -> "L"
    SourceQuality.Rainbow -> "Z"
  ManaSymbol.Variable -> Text.pack "X"
  -- Never printed (ManaSymbol.ConfinedX); the types it may actually be,
  -- or X where no mana may pay it.
  ManaSymbol.ConfinedX types -> if Set.null types then Text.pack "X" else Text.intercalate (Text.pack "/") (fmap manaType (Set.toList types))
  -- Never printed either.
  ManaSymbol.Endless _ -> Text.pack "X"

-- | A mana cost's symbols in order (CR 202.1); the pool writes {0} (CR 118.5) as
-- a cost of no symbols.
manaCost :: ManaCost.ManaCost -> Text.Text
manaCost m = case ManaCost.unwrap m of
  [] -> braced (Text.pack "0")
  symbols -> foldMap symbol symbols

-- | The letter a mana type's symbol carries (CR 107.4c).
manaType :: ManaType.ManaType -> Text.Text
manaType t = case t of
  ManaType.Colored c -> color c
  ManaType.Colorless -> Text.pack "C"

-- | The letter a colour's mana symbol carries (CR 107.4a). Unprinted: a gold or
-- pink one, which Parun.CardsSpec's check keeps out of costs and mana abilities.
color :: Color.Color -> Text.Text
color c = Text.pack $ case c of
  Color.White -> "W"
  Color.Blue -> "U"
  Color.Black -> "B"
  Color.Red -> "R"
  Color.Green -> "G"
  Color.Gold -> "Gold"
  Color.Pink -> "Pink"

-- | A cost as an activated ability or a keyword prints it: the mana first,
-- then each other component, separated by commas (CR 602.1a). The first
-- argument is what the card calls itself, the second how to print a keyword a
-- filter names. An unpayable cost (CR 118.6) prints nothing, so answers
-- nothing.
cost :: Text.Text -> (k -> [Text.Text]) -> Cost.Cost k -> [Text.Text]
cost self named written = do
  let c = case (Cost.mana whole, Cost.components whole) of
        -- Its mana is said in the component (CR 701.67a).
        (Just _, CostComponent.Waterbend _ : _) -> whole {Cost.mana = Just (ManaCost.MkManaCost [])}
        _ -> whole
      whole = ungrouped written
  mana <- case Cost.mana c of
    Nothing -> []
    Just m
      | Foldable.null (ManaCost.unwrap m) && not (Foldable.null (Cost.components c)) -> [[]]
      | otherwise -> [[manaCost m]]
  components <- paired self named (Cost.components c)
  -- Free: sacrificing the source after another component naming it joins
  -- that one, "Remove two pressure counters from this land and sacrifice it"
  -- (Hellion Crucible).
  joined <-
    components
      : do
        CostComponent.SacrificeThis : before : _ <- [reverse (Cost.components c)]
        Monad.guard (namesSelf before)
        (front, [previous, _]) <- [splitAt (Foldable.length components - 2) components]
        pure (front <> [previous <> Text.pack " and sacrifice it"])
        -- Free: sacrificing the source and another permanent joins the two,
        -- "Sacrifice this land and a creature you control" (Great Hall of
        -- Starnheim).
        <> do
          (i, (CostComponent.SacrificeThis, CostComponent.Sacrifice _)) <- zip [0 :: Int ..] (zip (Cost.components c) (drop 1 (Cost.components c)))
          (front, _ : other : back) <- [splitAt i components]
          Just rest <- [Text.stripPrefix (Text.pack "Sacrifice ") other]
          pure (front <> [Text.pack "Sacrifice " <> self <> Text.pack " and " <> rest] <> back)
        -- Free: two sacrifices side by side join as one, "Sacrifice a creature
        -- and a Swamp" (Viscerid Drone).
        <> do
          (i, (CostComponent.Sacrifice _, CostComponent.Sacrifice _)) <- zip [0 :: Int ..] (zip (Cost.components c) (drop 1 (Cost.components c)))
          Monad.guard (Foldable.length components == Foldable.length (Cost.components c))
          (front, first : second : back) <- [splitAt i components]
          Just rest <- [Text.stripPrefix (Text.pack "Sacrifice ") second]
          pure (front <> [first <> Text.pack " and " <> rest] <> back)
        -- Free: the source sacrificed or exiled last joins a component doing
        -- the same, "Sacrifice two lands and this artifact" (Sandstone
        -- Deadfall), "Exile two cards from your graveyard and this creature"
        -- (Zombie Assassin).
        <> do
          verb <- [Text.pack "Sacrifice ", Text.pack "Exile "]
          (front, [previous, final]) <- [splitAt (Foldable.length components - 2) components]
          Monad.guard (Foldable.length components >= 2 && final == verb <> self && Text.isPrefixOf verb previous)
          pure (front <> [previous <> Text.pack " and " <> self])
  pure (Text.intercalate (Text.pack ", ") (mana <> joined))

-- | A cost less its CostComponent.OneInstruction marks, which print nothing of
-- their own.
ungrouped :: Cost.Cost k -> Cost.Cost k
ungrouped c = c {Cost.components = filter (\component' -> case component' of CostComponent.OneInstruction _ -> False; _ -> True) (Cost.components c)}

-- | Each component of a cost, a card it moves and then that card's mana cost
-- paid joined as one phrase: "Exile a creature card from your graveyard and
-- pay its mana cost" (Back from the Brink).
paired :: Text.Text -> (k -> [Text.Text]) -> [CostComponent.CostComponent k] -> [[Text.Text]]
paired self named cs = case cs of
  [] -> [[]]
  moved@(CostComponent.MoveCardsFromGraveyard _) : CostComponent.PayManaCostOf ManaCostSource.OfMovedCard : rest -> do
    phrase <- component self named moved
    fmap ((phrase <> Text.pack " and pay its mana cost") :) (paired self named rest)
  one : rest -> (:) <$> component self named one <*> paired self named rest

-- | Whether a cost component names the object the cost is on, so that the
-- effect after it may call that object "it" (Mogg Mob, Triskelion).
namesSelf :: CostComponent.CostComponent k -> Bool
namesSelf c = case c of
  CostComponent.SacrificeThis -> True
  CostComponent.ReturnThis -> True
  CostComponent.ExertThis -> True
  CostComponent.MoveThisFrom _ -> True
  CostComponent.RemoveCountersFromThis _ -> True
  CostComponent.RemoveCounters r -> case CountersFromPermanents.whichPermanent r of
    Filter.Type.IsSource -> True
    _ -> False
  _ -> False

-- | One non-mana component of a cost: "{T}", "Sacrifice a Mountain",
-- "Discard two cards", "Remove a +1/+1 counter from this creature", "Tap an
-- untapped creature you control", "Pay {E}{E}", "Flip a coin" (CR 701.21a,
-- CR 701.9a, CR 118.1, CR 107.14, CR 705.1).
component :: Text.Text -> (k -> [Text.Text]) -> CostComponent.CostComponent k -> [Text.Text]
component self named c =
  let card = Filter.MkNoun (Text.pack "card") (Just (Text.pack "cards"))
      permanent = Filter.MkNoun (Text.pack "permanent") (Just (Text.pack "permanents"))
      energy = braced (Text.pack "E")
   in case c of
        CostComponent.TapThis -> [braced (Text.pack "T")]
        CostComponent.UntapThis -> [braced (Text.pack "Q")]
        -- The permanent granting the ability being paid for (Surestrike Trident).
        CostComponent.Unattach (Filter.Type.IsBound s) | s == Target.grantingSlot -> [Text.pack "Unattach " <> self]
        CostComponent.ExertThis -> [Text.pack "Exert " <> self]
        CostComponent.SacrificeThis -> [Text.pack "Sacrifice " <> self]
        CostComponent.PayLife (CostAmount.Fixed n) -> [Text.pack ("Pay " <> show n <> " life")]
        CostComponent.PayLife (CostAmount.Announced _) -> [Text.pack "Pay X life"]
        CostComponent.PayComputedLife (ComputedLife.HalfLife rounding) -> [Text.pack ("Pay half your life, rounded " <> (case rounding of Rounding.Up -> "up"; Rounding.Down -> "down"))]
        CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed n)) f axes) -> do
          p <- Filter.phrase f named
          fmap (Text.pack "Sacrifice " <>) (some (toInteger n) (Filter.MkNoun (Text.pack "permanent") (Just (Text.pack "permanents"))) (Filter.merge p (Filter.MkPhrase [] [] (fmap Filter.apart (Set.toList axes)))))
        CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Announced _)) f axes) | Set.null axes -> do
          p <- Filter.phrase f named
          fmap (Text.pack "Sacrifice X " <>) (Filter.describe Filter.Plural permanent p)
        CostComponent.ExilePermanents e | ExilePermanents.zone e == Zone.Battlefield -> do
          p <- Filter.phrase (ExilePermanents.whichPermanents e) named
          fmap (Text.pack "Exile " <>) (some (toInteger (ExilePermanents.count e)) permanent p)
        -- Faerie Impostor's and the Lairs' "unless you return ... to its owner's hand".
        CostComponent.ReturnPermanents (ReturnPermanents.MkReturnPermanents (CostAmount.Fixed n) f Zone.Hand) -> do
          p <- Filter.phrase f named
          returned <- some (toInteger n) permanent p
          [Text.pack "Return " <> returned <> Text.pack (if n == 1 then " to its owner's hand" else " to their owner's hand")]
        CostComponent.DiscardCards (DiscardCards.MkDiscardCards ObjectCount.Every (Filter.Type.And []) _ Nothing axes) | Set.null axes -> [Text.pack "Discard your hand"]
        CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Announced _)) (Filter.Type.And []) CardSelection.ByChoice Nothing axes) | Set.null axes -> [Text.pack "Discard X cards"]
        CostComponent.RevealCardsFromHand (CardsFromHand.MkCardsFromHand ObjectCount.Every (Filter.Type.And []) Nothing) -> [Text.pack "Reveal your hand"]
        -- Free: "in your hand", as a morph cost says it.
        CostComponent.RevealCardsFromHand (CardsFromHand.MkCardsFromHand (ObjectCount.Exactly (CostAmount.Fixed n)) f Nothing) -> do
          p <- Filter.phrase f named
          shown <- some (toInteger n) card (Filter.merge p (Filter.MkPhrase [] [card] []))
          fmap ((Text.pack "Reveal " <> shown) <>) [Text.pack " from your hand", Text.pack " in your hand"]
        CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed n)) f CardSelection.AtRandom Nothing axes) | Set.null axes -> do
          p <- Filter.phrase f named
          fmap (\phrase -> Text.pack "Discard " <> phrase <> Text.pack " at random") (some (toInteger n) card (Filter.merge p (Filter.MkPhrase [] [card] [])))
        CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed n)) f CardSelection.ByChoice sharing axes) -> do
          p <- Filter.phrase f named
          -- Sphinx of the Chimes's "with the same name" (CR 201.2a).
          shared <- case sharing of
            Nothing -> [[]]
            Just Trait.Name | n > 1 -> [[Filter.MkQualifier (Text.pack "with the same name") (Text.pack "with the same name")]]
            Just _ -> []
          fmap (Text.pack "Discard " <>) (some (toInteger n) card (Filter.merge p (Filter.MkPhrase [] [card] (shared <> fmap Filter.apart (Set.toList axes)))))
            <> do
              Monad.guard (n == 1 && Maybe.isNothing sharing && Set.null axes)
              Filter.Type.Or [left, right] <- [f]
              one <- singular named card left
              other <- singular named card right
              -- Free: an article on the second too (Steamcore Scholar).
              others <- [other, Prose.article other <> Text.pack " " <> other]
              pure (Text.pack "Discard " <> Prose.article one <> Text.pack " " <> one <> Text.pack " or " <> others)
        CostComponent.CollectEvidence _ (CostAmount.Fixed n) -> [Text.pack ("Collect evidence " <> show n)]
        CostComponent.Behold (Behold.MkBehold n f Nothing Zone.Hand) -> do
          p <- Filter.phrase f named
          fmap (Text.pack "Behold " <>) (some (toInteger n) permanent p)
        CostComponent.MoveTopOfLibrary (MoveTopOfLibrary.MkMoveTopOfLibrary 1 Zone.Exile) -> [Text.pack "Exile the top card of your library"]
        CostComponent.PutCountersOnThis (CountersOnThis.MkCountersOnThis kind (CostAmount.Fixed n) Nothing) -> do
          word <- counterWord named kind
          placed <- counted (word <> Text.pack " ") (toInteger n)
          [Text.pack "Put " <> placed <> Text.pack " on " <> self]
        CostComponent.Waterbend (CostAmount.Fixed n) -> [Text.pack ("Waterbend {" <> show n <> "}")]
        CostComponent.Waterbend _ -> [Text.pack "Waterbend {X}"]
        CostComponent.Forage (Filter.Type.And []) -> [Text.pack "Forage"]
        CostComponent.Blight (BlightCost.MkBlightCost (CostAmount.Fixed n) Nothing) -> [Text.pack ("Blight " <> show n)]
        CostComponent.Blight (BlightCost.MkBlightCost (CostAmount.Fixed n) (Just (ChosenCounters.MkChosenCounters kind f))) -> do
          word <- counterWord named kind
          placed <- counted (word <> Text.pack " ") (toInteger n)
          onto <- some 1 permanent =<< Filter.phrase f named
          [Text.pack "Put " <> placed <> Text.pack " on " <> onto]
        CostComponent.PlayersAct (PlayersActCost.MkPlayersActCost (PlayerCostAction.GainLife n) _ GroupQuantifier.EachMember) -> [Text.pack ("Each other player gains " <> show n <> " life")]
        CostComponent.PlayersAct (PlayersActCost.MkPlayersActCost (PlayerCostAction.GainLife n) _ _) -> [Text.pack ("An opponent gains " <> show n <> " life")]
        CostComponent.PlayersAct (PlayersActCost.MkPlayersActCost (PlayerCostAction.CreateToken token) _ _) -> do
          let colors = Set.toList (VanillaCreatureToken.colors token)
              typeLine = TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Creature) (VanillaCreatureToken.subtypes token)
              stat n = Quantity.Literal (toInteger n)
              name = CardName.MkCardName (Text.unwords (fmap Subtype.subtypeWord (VanillaCreatureToken.subtypes token) <> [Text.pack "Token"]))
              face = Face.bare name Nothing Nothing (Set.fromList colors) typeLine (Just (Power.MkPower (stat (VanillaCreatureToken.power token)))) (Just (Toughness.MkToughness (stat (VanillaCreatureToken.toughness token)))) Map.empty
          (one, _) <- Face.token (const []) Card.MkCard {Card.layout = Layout.Normal, Card.synthetic = False, Card.unCard = False, Card.variant = Nothing, Card.faces = pure face}
          [Text.pack "Have an opponent create " <> Prose.article one <> Text.pack " " <> one]
        -- The codec admits only a player a slot names: a target (Tresserhorn's
        -- Lord, Returned), or the resolving controller, whom only an "unless"
        -- names (Decoy Gambit).
        CostComponent.PlayersAct (PlayersActCost.MkPlayersActCost (PlayerCostAction.DrawCards n) players _) -> do
          Monad.guard (players /= PlayerRef.InSlot Target.youSlot)
          fmap (Text.pack "Have target opponent draw " <>) (some (toInteger n) card (Filter.MkPhrase [] [card] []))
        CostComponent.AddMana t -> [Text.pack "Add " <> braced (manaType t)]
        CostComponent.GainControl f -> fmap (Text.pack "Gain control of " <>) (some 1 permanent =<< Filter.phrase f named)
        CostComponent.PutCountersOnPayer (CountersOnPayer.MkCountersOnPayer kind n) ->
          fmap (Text.pack "Get " <>) (counted (playerCounterWord kind <> Text.pack " ") (toInteger n))
        -- A loyalty symbol, its minus a minus sign (CR 107.7, CR 606.4).
        CostComponent.AddLoyaltyToThis 0 -> [Text.pack "[0]"]
        CostComponent.AddLoyaltyToThis n -> [Text.pack ("[+" <> show n <> "]")]
        CostComponent.RemoveLoyaltyFromThis (CostAmount.Fixed n) | n > 0 -> [Text.pack ("[\8722" <> show n <> "]")]
        CostComponent.RemoveLoyaltyFromThis (CostAmount.Announced _) -> [Text.pack "[\8722X]"]
        CostComponent.ReturnThis -> [Text.pack "Return " <> self <> Text.pack " to its owner's hand"]
        CostComponent.RevealThis -> [Text.pack "Reveal " <> self <> Text.pack " from your hand"]
        CostComponent.FlipCoin -> [Text.pack "Flip a coin"]
        CostComponent.RollDie sides -> [Text.pack ("Roll a d" <> show sides)]
        CostComponent.DrawCard -> [Text.pack "Draw a card"]
        CostComponent.GiveUpLandPlay -> [Text.pack "Pay {D}"]
        CostComponent.GiveFromOutsideTheGame _ -> []
        CostComponent.FromOutsideTheGame _ -> []
        CostComponent.PayManaCostOf (ManaCostSource.OfObject Hop.Itself) -> [Text.pack "Pay " <> self <> Text.pack "'s mana cost"]
        CostComponent.PayManaCostOf (ManaCostSource.OfObject Hop.Host) -> fmap (\noun -> Text.pack "Pay enchanted " <> Text.pack noun <> Text.pack "'s mana cost") ["creature", "artifact", "enchantment", "land", "permanent"]
        CostComponent.MoveThisFrom (MoveThisFrom.MkMoveThisFrom zone destination) -> case (zone, destination) of
          (Zone.Battlefield, CostDestination.Exile) -> [Text.pack "Exile " <> self]
          (Zone.Battlefield, CostDestination.LibraryBottom) -> [Text.pack "Put " <> self <> Text.pack " on the bottom of its owner's library"]
          (Zone.Graveyard, CostDestination.Exile) -> [Text.pack "Exile " <> self <> Text.pack " from your graveyard"]
          (Zone.Hand, CostDestination.Exile) -> [Text.pack "Exile " <> self <> Text.pack " from your hand"]
          (Zone.Graveyard, CostDestination.LibraryBottom) -> [Text.pack "Put " <> self <> Text.pack " from your graveyard on the bottom of your library"]
          _ -> []
        CostComponent.PayPlayerCounters PlayerCounterKind.Energy (CostAmount.Fixed n) | n > 0 -> [Text.pack "Pay " <> Prose.symbols energy (toInteger n)]
        CostComponent.PayPlayerCounters PlayerCounterKind.Energy (CostAmount.Announced _) -> [Text.pack "Pay X " <> energy]
        CostComponent.TapPermanents (TapPermanents.MkTapPermanents (CostAmount.Fixed n) f sharing becoming) | Maybe.isNothing sharing || n > 1 -> do
          -- Free: "two artifacts and/or creatures" (Adaptive Gemguard).
          p <- ListUtils.nubOrd (Filter.phrase f named <> Filter.phraseJoining Filter.Inclusive f named)
          turned <- some (toInteger n) permanent p
          let verb = case becoming of
                TapState.Tapped -> Text.pack "Tap "
                TapState.Untapped -> Text.pack "Untap "
          shared <- case sharing of
            Nothing -> [Text.empty]
            Just Trait.CreatureType -> [Text.pack " that share a creature type"]
            Just _ -> []
          [verb <> turned <> shared]
        CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard ObjectCount.Every (Filter.Type.And []) CostDestination.Exile (PlayerScope.Related PlayerRelation.You) Nothing) -> [Text.pack "Exile all cards from your graveyard"]
        CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard (ObjectCount.Exactly (CostAmount.Announced _)) f CostDestination.Exile (PlayerScope.Related PlayerRelation.You) Nothing) -> do
          p <- Filter.phrase f named
          moved <- Filter.describe Filter.Plural card (Filter.merge p (Filter.MkPhrase [] [card] []))
          [Text.pack "Exile X " <> moved <> Text.pack " from your graveyard"]
        CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard (ObjectCount.Exactly (CostAmount.Fixed n)) f destination scope sharing) -> do
          p <- Filter.phrase f named
          moved <- some (toInteger n) card (Filter.merge p (Filter.MkPhrase [] [card] []))
          case (destination, scope, sharing) of
            (CostDestination.Exile, PlayerScope.Related PlayerRelation.You, Nothing) -> [Text.pack "Exile " <> moved <> Text.pack " from your graveyard"]
            (CostDestination.LibraryBottom, PlayerScope.Related PlayerRelation.You, Nothing) -> [Text.pack "Put " <> moved <> Text.pack " from your graveyard on the bottom of your library"]
            (CostDestination.Hand, PlayerScope.Related PlayerRelation.You, Nothing) -> [Text.pack "Return " <> moved <> Text.pack " from your graveyard to your hand"]
            -- Night Soil's and Jötun Grunt's "from a single graveyard" (CR 400.3).
            (CostDestination.Exile, PlayerScope.Related PlayerRelation.AnyPlayer, Just Trait.Owner) | n > 1 -> [Text.pack "Exile " <> moved <> Text.pack " from a single graveyard"]
            (CostDestination.LibraryBottom, PlayerScope.Related PlayerRelation.AnyPlayer, Just Trait.Owner) | n > 1 -> [Text.pack "Put " <> moved <> Text.pack " from a single graveyard on the bottom of their owner's library"]
            _ -> []
        -- CR 404.2: the top card is the last one to arrive, Alms' "the top card",
        -- Necratog's "the top creature card" and Spinning Darkness's "the top
        -- three black cards".
        CostComponent.ExileTopFromGraveyard (ExileTopFromGraveyard.MkExileTopFromGraveyard n f) -> do
          top <-
            if n == 1
              then singular named card f
              else do
                p <- Filter.phrase f named
                many <- Filter.describe Filter.Plural card (Filter.merge p (Filter.MkPhrase [] [card] []))
                [Prose.cardinal (toInteger n) <> Text.pack " " <> many]
          [Text.pack "Exile the top " <> top <> Text.pack " of your graveyard"]
        CostComponent.MoveCardsFromHand (MoveCardsFromHand.MkMoveCardsFromHand (CostAmount.Fixed n) f destination) -> do
          p <- Filter.phrase f named
          moved <- some (toInteger n) card (Filter.merge p (Filter.MkPhrase [] [card] []))
          case destination of
            CostDestination.Exile -> [Text.pack "Exile " <> moved <> Text.pack " from your hand"]
            CostDestination.LibraryTop -> [Text.pack "Put " <> moved <> Text.pack " from your hand on top of your library"]
            CostDestination.LibraryBottom -> []
            CostDestination.Hand -> []
        CostComponent.RemoveCountersFromThis (CountersOnThis.MkCountersOnThis kind (CostAmount.Fixed n) Nothing) -> do
          word <- counterWord named kind
          removed <- counted (word <> Text.pack " ") (toInteger n)
          [Text.pack "Remove " <> removed <> Text.pack " from " <> self]
        CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents amount which f spread _) -> do
          word <- case which of
            WhichCounters.OfKind kind -> fmap (<> Text.pack " ") (counterWord named kind)
            WhichCounters.OfAnyKind -> [Text.empty]
          removed <- case (spread, amount) of
            (_, ObjectCount.Every) -> [Text.pack "all " <> word <> Text.pack "counters"]
            (CounterSpread.FromAmongAtLeast, ObjectCount.Exactly (CostAmount.Fixed 0)) -> [Text.pack "any number of " <> word <> Text.pack "counters"]
            (CounterSpread.FromAmongAtLeast, ObjectCount.Exactly (CostAmount.Fixed 1)) -> [Text.pack "one or more " <> word <> Text.pack "counters"]
            (CounterSpread.FromAmongAtLeast, _) -> []
            -- Refused by Parun.Codec.CountersFromPermanents.
            (CounterSpread.FromAmongAtMost, _) -> []
            (_, ObjectCount.Exactly (CostAmount.Fixed n)) -> counted word (toInteger n)
            (_, ObjectCount.Exactly (CostAmount.Announced _)) -> [Text.pack "X " <> word <> Text.pack "counters"]
            (_, ObjectCount.Exactly (CostAmount.PlayerCount _)) -> []
          from <- case (f, spread) of
            (Filter.Type.IsSource, _) -> [self]
            (_, CounterSpread.FromOne) -> some 1 permanent =<< Filter.phrase f named
            _ -> fmap (Text.pack "among " <>) (Filter.describe Filter.Plural permanent =<< Filter.phrase f named)
          [Text.pack "Remove " <> removed <> Text.pack " from " <> from]
        _ -> []

-- | So many counters, the kind's word given with its trailing space or empty
-- for counters of any kind: "a +1/+1 counter", "three counters" (CR 122.1).
counted :: Text.Text -> Integer -> [Text.Text]
counted word n =
  let single = word <> Text.pack "counter"
   in if n == 1
        then [Prose.article single <> Text.pack " " <> single]
        else
          if n > 1
            then [Prose.cardinal n <> Text.pack " " <> word <> Text.pack "counters"]
            else []

-- | A counter's kind as the word before "counter": "+1/+1", "flying" (CR
-- 122.1).
counterWord :: (k -> [Text.Text]) -> CounterKind.CounterKind k -> [Text.Text]
counterWord named kind =
  let -- A +X/+Y counter's half, "-0" where the other half is negative.
      signed other n
        | n > 0 = Text.pack ("+" <> show n)
        | n < 0 = Text.pack (show n)
        | other < 0 = Text.pack "-0"
        | otherwise = Text.pack "+0"
   in case kind of
        CounterKind.PlusOnePlusOne -> [Text.pack "+1/+1"]
        CounterKind.MinusOneMinusOne -> [Text.pack "-1/-1"]
        CounterKind.Keyword k -> named k
        CounterKind.UnsafePowerToughness p t -> [signed t p <> Text.pack "/" <> signed p t]
        CounterKind.Named n -> [CounterName.unwrap n]
        CounterKind.Loyalty -> [Text.pack "loyalty"]
        CounterKind.Lore -> [Text.pack "lore"]
        CounterKind.Defense -> [Text.pack "defense"]
        CounterKind.Time -> [Text.pack "time"]
        CounterKind.Fade -> [Text.pack "fade"]
        CounterKind.Age -> [Text.pack "age"]
        CounterKind.Shield -> [Text.pack "shield"]
        CounterKind.Finality -> [Text.pack "finality"]
        CounterKind.Stun -> [Text.pack "stun"]
        CounterKind.Level -> [Text.pack "level"]
        CounterKind.Hone -> [Text.pack "hone"]
        CounterKind.BasePowerToughness p t -> case (p, t) of
          (Just n, Nothing) -> [Text.pack ("base power " <> show n)]
          (Nothing, Just n) -> [Text.pack ("base toughness " <> show n)]
          _ -> []

-- | A player counter's kind as the word before "counter": "poison" (CR 122.1).
playerCounterWord :: PlayerCounterKind.PlayerCounterKind -> Text.Text
playerCounterWord kind = Text.pack $ case kind of
  PlayerCounterKind.Energy -> "energy"
  PlayerCounterKind.Ticket -> "ticket"
  PlayerCounterKind.Poison -> "poison"
  PlayerCounterKind.Rad -> "rad"
  PlayerCounterKind.Experience -> "experience"
  PlayerCounterKind.Point -> "point"
  PlayerCounterKind.Contract -> "contract"
  PlayerCounterKind.Merch -> "merch"
  PlayerCounterKind.Spark -> "spark"
  PlayerCounterKind.Token -> "token"

-- | One object of a filter, named as a card: "land card", "Shrine card".
singular :: (k -> [Text.Text]) -> Filter.Noun -> Filter.Type.Filter k -> [Text.Text]
singular named card f = do
  p <- Filter.phrase f named
  Filter.describe Filter.Singular card (Filter.merge p (Filter.MkPhrase [] [card] []))

-- | So many objects a phrase describes: "a Mountain", "another creature",
-- "three Forests".
some :: Integer -> Filter.Noun -> Filter.Phrase -> [Text.Text]
some n fallback p
  | n == 1 = do
      one <- Filter.describe Filter.Singular fallback p
      let plain = maybe (Prose.article one <> Text.pack " " <> one) (Text.pack "another " <>) (Text.stripPrefix (Text.pack "other ") one)
       in plain : articled one
  | n > 1 = do
      many <- Filter.describe Filter.Plural fallback p
      [Prose.cardinal n <> Text.pack " " <> many]
  | otherwise = []

-- | Free: "another creature or an enchantment" (Skophos Warleader), each
-- alternative of a disjunction with its own article, as "another creature or
-- enchantment" (Anje's neighbours) shares one, and "an artifact or another
-- creature" (Malevolent Noble), the "other" on the second alternative.
articled :: Text.Text -> [Text.Text]
articled one = case Text.Extra.splitOn (' ' :| "or ") one of
  [first, second] | Just rest <- Text.stripPrefix (Text.pack "other ") first -> [Text.pack "another " <> rest <> Text.pack " or " <> Prose.article second <> Text.pack " " <> second]
  [first, second] | Just rest <- Text.stripPrefix (Text.pack "other ") second -> [Prose.article first <> Text.pack " " <> first <> Text.pack " or another " <> rest]
  _ -> []

-- | A cost as the instruction to pay it, in the second person and the third:
-- ("pay {3}", "pays {3}"), ("sacrifice a Mountain", "sacrifices a
-- Mountain") (CR 118.12). A cost of mana and something else, or of two
-- things other than mana, is not spelled out here.
payment :: Text.Text -> (k -> [Text.Text]) -> Cost.Cost k -> [(Text.Text, Text.Text)]
payment self named c = case (Cost.mana c, Cost.components c) of
  (Just m, []) -> [(Text.pack "pay " <> manaCost m, Text.pack "pays " <> manaCost m)]
  -- "Discard your hand" is "discards their hand" for a third person (Perplex).
  (mana, [CostComponent.DiscardCards (DiscardCards.MkDiscardCards ObjectCount.Every (Filter.Type.And []) _ Nothing axes)]) | Set.null axes && maybe True (Foldable.null . ManaCost.unwrap) mana -> [(Text.pack "discard your hand", Text.pack "discards their hand")]
  -- Likewise "their graveyard" (Grip of Amnesia).
  (mana, [CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard ObjectCount.Every (Filter.Type.And []) CostDestination.Exile (PlayerScope.Related PlayerRelation.You) Nothing)]) | maybe True (Foldable.null . ManaCost.unwrap) mana -> [(Text.pack "exile all cards from your graveyard", Text.pack "exiles all cards from their graveyard")]
  -- Gravestorm's "exile a card from their graveyard".
  (mana, [CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.Type.And []) CostDestination.Exile (PlayerScope.Related PlayerRelation.You) Nothing)]) | maybe True (Foldable.null . ManaCost.unwrap) mana -> [(Text.pack "exile a card from your graveyard", Text.pack "exiles a card from their graveyard")]
  (mana, [one]) | maybe True (Foldable.null . ManaCost.unwrap) mana -> do
    text <- component self named one
    Monad.guard (maybe False (Char.isAlpha . fst) (Text.uncons text))
    let (verb, rest) = Text.Extra.breakOn (Text.pack " ") (Prose.decapitalise text)
    -- Free: "sacrifices a creature", or "... of their choice" (Indulgent
    -- Tormentor), the same payment.
    tail' <-
      rest : do
        CostComponent.Sacrifice {} <- [one]
        pure (rest <> Text.pack " of their choice")
    [(verb <> tail', verb <> Text.pack "s" <> tail')]
  _ -> []

-- | 'payment' of a cost offering a choice. Of two options, free in whether the
-- second repeats a shared "pay": "pays {1} or 1 life" (Erosion), "sacrifices a
-- creature of their choice or pays 3 life" (Indulgent Tormentor).
paymentChoice :: Text.Text -> (k -> [Text.Text]) -> NonEmpty.NonEmpty (Cost.Cost k) -> [(Text.Text, Text.Text)]
paymentChoice self named options =
  let verb = Text.pack "pay "
   in case options of
        only :| [] -> payment self named only
        one :| [other] -> do
          (second, third) <- payment self named one
          (second', third') <- payment self named other
          let either' a b = a <> Text.pack " or " <> b
          case (Text.stripPrefix verb second, Text.stripPrefix verb second') of
            (Just _, Just rest) -> [(either' second rest, either' third rest)]
            _ -> []
            <> [(either' second second', either' third third')]
            -- Two removals from one source share its "from" (Ion Storm: "remove
            -- a +1/+1 counter or a charge counter from a permanent you control").
            <> Maybe.maybeToList ((,) <$> shareFrom second second' <*> shareFrom third third')
        _ -> []

-- | Two costs naming one " from ..." tail, said once: the second's verb dropped.
shareFrom :: Text.Text -> Text.Text -> Maybe Text.Text
shareFrom a b = do
  let sep = Text.pack " from "
      (headA, tailA) = Text.breakOn sep a
      (headB, tailB) = Text.breakOn sep b
  Monad.guard (not (Text.null tailA) && tailA == tailB)
  (_, objectB) <- Just (Text.breakOn (Text.pack " ") headB)
  Just (headA <> Text.pack " or" <> objectB <> tailA)

-- | A cost following a keyword: "Echo {1}{G}" for a cost of mana alone, and
-- otherwise the cost as a sentence after a dash, "Ward--Pay 3 life." (CR
-- 702.21a).
keyworded :: Text.Text -> (k -> [Text.Text]) -> Text.Text -> Cost.Cost k -> [Text.Text]
keyworded self named name c = do
  text <- cost self named c
  pure $ case Cost.components c of
    [] -> name <> Text.pack " " <> text
    _ -> name <> Text.pack "\8212" <> Prose.sentence text

braced :: Text.Text -> Text.Text
braced text = Text.pack "{" <> text <> Text.pack "}"
