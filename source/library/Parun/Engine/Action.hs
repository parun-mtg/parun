{-# LANGUAGE Safe #-}

module Parun.Engine.Action where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence (ViewL ((:<)))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Companion as Companion
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Dice as Dice
import qualified Parun.Engine.EndEffect as EndEffect
import qualified Parun.Engine.FaceDown as FaceDown
import qualified Parun.Engine.Foretell as Foretell
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Ignore as Ignore
import qualified Parun.Engine.LaterPayment as LaterPayment
import qualified Parun.Engine.Motivate as Motivate
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Planechase as Planechase
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Plot as Plot
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Room as Room
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.SuperHaste as SuperHaste
import qualified Parun.Engine.Suspend as Suspend
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.Action as Action
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Companion as Companion.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ModifiedRoll as ModifiedRoll
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- The land plays this player may make right now: CR 305.1's land cards in their
-- hand plus the ones an effect lets them play from elsewhere, minus the ones an
-- effect prohibits, each paired with CR 712.9's chosen face (Nothing where no
-- face is chosen -- see Parun.Engine.Card.landFaces).
--
-- Exile's permission is read through Cast's own zoneCandidates: exile is filed
-- by owner, and CR 601.3's permission may reach a land somebody else owns.
--
-- The OBJECT-BORNE permission is read with Cast.permitsLandPlayUnderPermission
-- and not Cast.permitsCastFromExile: the plotted and foretold permissions that
-- one also folds in each say "may cast it" (CR 702.170d, CR 702.143a), which
-- does not reach a land play (CR 601.1a).
--
-- ONE CARD MAY APPEAR TWICE: a modal double-faced card with two land faces
-- offers both (CR 712.9;
-- data/scenarios/brightclimb-pathway-is-played-as-either-land-face.json).
--
-- The PROHIBITION is asked here and not in legalActions' `canPlayLand` gate,
-- because it is per-CARD rather than per-turn: CR 305.2/305.3's limits settle
-- the whole list at once, while Null Chamber's stops one card by name. It is
-- asked per land FACE, against the one the player chooses (CR 712.9,
-- Cast.playableFaces): a face's ban leaves the other one playable, as CR 712.16
-- has the chooser name one of the two. The object is read as turned up first
-- (CR 406.3a, Cast.turnedUpForPlay): a land exiled face down is face up by the
-- time it is played.
--
-- CR 116.2a / 118.3: a land with a mana cost is offered only where that cost can
-- be paid (Cast.landPlayAffordable).
playableLands :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, Maybe CardName.CardName)]
playableLands pid gs = fmap (\(oid, mName, _) -> (oid, mName)) (landPlays (Projection.projectOffBoard gs) (PlayerEffect.applying pid gs) pid gs)

-- playableLands, each play saying whether it is made as a copy (True), whose
-- timing Cast.playAsCopyCandidates has already asked. `offBoard` is a
-- Projection.projectOffBoard map of `gs`, and `effects` is `pid`'s
-- PlayerEffect.applying list on it.
landPlays :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, Maybe CardName.CardName, Bool)]
landPlays offBoard effects pid gs =
  let playable oid = case (Game.lookupLayerOne oid gs, Game.cardOfHandMember oid gs) of
        (Just obj, Just card) ->
          let native = fmap (\(mName, _) -> (oid, mName, False)) (filter (\(mName, _) -> (Set.member oid open || permitted oid mName) && Cast.landPlayAffordable pid oid mName gs) (Cast.playableFaces effects pid oid obj card gs))
              -- CR 305.1 / 707.2: a card a play-as-copy permission opens
              -- (Dakkon Blackblade Avatar), played as no face of its own, and
              -- only while some card it could be a copy of may be played now,
              -- CR 101.2's prohibitions and the timing asked of each copy
              -- (Cast.playAsCopyCandidates). Where the card is playable as
              -- itself as well, Cast.playLand asks the printed "may" instead.
              asCopy = Monad.guard (Foldable.null native && not (Foldable.null (Cast.playAsCopyCandidates effects pid oid gs))) *> [(oid, Nothing, True)]
           in native <> asCopy
        _ -> []
      -- CR 305.1's own zone, which needs no permission.
      fromHand = Game.zoneMembers Zone.Hand pid gs
      -- The grant narrows no land (Parun.Types.PlayerEffect.PlayLandsFrom), so
      -- it is asked once per pile rather than per card. Nubbed: two grants
      -- naming one pile would otherwise offer every land in it twice.
      --
      -- Read through Cast.pileCandidates and never Game.zoneMembers, so "from
      -- the top of your library" (Future Sight) means one card here as it does
      -- for casts.
      fromGranted = ListUtils.nubOrd (Foldable.concatMap (\(zone, owner) -> Cast.pileCandidates zone owner gs) (PlayerEffect.playLandPiles effects pid gs))
      -- CR 305.1 / 601.3: a Play-verb permission (Serra Paragon) narrows by
      -- card and has a budget, so each land in the piles it opens is asked
      -- whether a use is left for it, as CR 712.9's chosen face: Muldrotha's
      -- land row admits Zof Consumption as Zof Bloodbog.
      permitted oid mName = not (Foldable.null (PlayerEffect.landPermissionsFrom pid (Game.castOrigin (Game.zoneOf oid gs)) oid (Cast.asPlayed oid mName gs)))
      fromPermitted = Foldable.concatMap (\(zone, owner) -> Cast.pileCandidates zone owner gs) (PlayerEffect.playPermissionPiles effects pid gs)
      -- Per card instead, because CR 716.3d's permission is state on ONE
      -- incarnation naming ONE player: an exiled one, or a graveyard one
      -- GrantPlayFromExile's zone wrote it on (Ark of Hunger).
      fromPermission = do
        zone <- [Zone.Exile, Zone.Graveyard]
        oid <- Cast.zoneCandidates zone pid gs
        Monad.guard (Cast.permitsLandPlayUnderPermission pid oid gs)
        pure oid
      -- CR 702.187c: per card as well, the permission being the card's own.
      fromMayhem = filter (\oid -> PlayerEffect.mayPlayByMayhem pid oid gs) (Game.zoneMembers Zone.Graveyard pid gs)
      -- CR 601.3 / 305.1: per card too, the permission being an ability the
      -- card has where it lies (CastingPermission.PlayFromGraveyard), so it is
      -- read through the projection and a layer-6 removal takes it away.
      graveyard = Game.zoneMembers Zone.Graveyard pid gs
      fromGraveyard = filter (\oid -> PlayerEffect.mayPlayFromOwnGraveyard offBoard PermissionVerb.Play pid oid gs) graveyard
      -- Every card here is open whichever land face it is played as.
      open = Set.fromList (fromHand <> fromGranted <> fromPermission <> fromMayhem <> fromGraveyard)
      -- CR 400.11: the cards outside the game Event.offerOutside stood in
      -- for, which only a Play-verb permission opens.
      fromOutside = Game.standInsOf pid gs
   in Foldable.concatMap playable (ListUtils.nubOrd (fromHand <> fromGranted <> fromPermitted <> fromPermission <> fromMayhem <> fromGraveyard <> fromOutside))

-- The cards in this player's hand whose text grants CR 116.2e's special action.
--
-- Read through Projection.specialActionsOf (CR 613.1f), since an effect may
-- take the ability away in the hand: Patriar's Humiliation's perpetual "loses
-- all abilities". A hand member with no card behind it (a token, an ability)
-- contributes nothing.
discardableCards :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
discardableCards pid gs =
  let grantsIt oid = Maybe.isJust (Game.cardOfHandMember oid gs) && Foldable.elem SpecialAction.DiscardThisAnyTime (Projection.specialActionsOf oid gs)
   in filter grantsIt (Game.zoneMembers Zone.Hand pid gs)

-- CR 307.5: the objects granting this player a sorcery-timed special action
-- (SpecialAction.PerformAsASorcery) they may take now: a face-up plane whose
-- "you" they are (CR 311.4, 901.6; either member of the planar team, CR
-- 901.12c). data/scenarios/planechase's "CR 901.12c Talon Gates lets the planar
-- controller's teammate suspend a card" proves the teammate's.
--
-- Unprinted: such an action printed on anything but a plane, which this does
-- not read;
-- Parun.EffectLintSpec's "only a plane grants a sorcery-timed special action"
-- keeps it out of card data.
--
-- Implementation-defined: offered whether or not its effects would change
-- anything (Talon Gates with no nonland card in hand); the CR is silent.
sorcerySpeedGrants :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
sorcerySpeedGrants pid gs =
  let grantsIt oid = Foldable.any (\controller -> Foldable.elem pid (Plane.planarYous oid controller gs)) (Planechase.controllerOfFaceUp oid gs) && Foldable.any isSorcerySpeed (Projection.specialActionsOf oid gs)
      isSorcerySpeed action = case action of
        SpecialAction.PerformAsASorcery _ -> True
        _ -> False
      -- A permanent with a plane's abilities, its controller being the "you"
      -- (polis-the-planeshifter-suspends-a-card-with-talon-gates).
      lentTo oid = Foldable.any isSorcerySpeed (Projection.chosenCardActions oid gs) && Projection.controllerOf oid gs == Just pid && Foldable.any isSorcerySpeed (Projection.specialActionsOf oid gs)
   in if Turn.sorcerySpeedWindow pid gs then filter grantsIt (Planechase.faceUp gs) <> filter lentTo (Set.toAscList (GameState.battlefield gs)) else []

-- The card a play or a cast takes, the only actions a stand-in for a card
-- outside the game (Event.offerOutside) is offered for.
playedObject :: Action.Action -> Maybe ObjectId.ObjectId
playedObject action = case action of
  Action.Play oid _ -> Just oid
  Action.Cast oid _ _ -> Just oid
  Action.CastAsAnother oid _ -> Just oid
  _ -> Nothing

legalActions :: PlayerId.PlayerId -> GameState.GameState -> [Action.Action]
legalActions pid = fst . legalMenu pid

-- | legalActions' menu, and whether it offers anything beyond Pass, asked of
-- the same per-state sweeps. The menu stays lazy: the second answer probes
-- the land plays and CR 605.3a's mana abilities before the hand-wide
-- castability walk, so a grant whose player holds an untapped mana source
-- learns it has a choice without casting-checking its hand.
legalMenu :: PlayerId.PlayerId -> GameState.GameState -> ([Action.Action], Bool)
legalMenu pid gs = legalMenuGiven (Snapshot.whole gs) pid

-- | legalMenu off a snapshot, perhaps one taken of an earlier state
-- (Engine.priorityDecision).
legalMenuGiven :: Snapshot.Snapshot -> PlayerId.PlayerId -> ([Action.Action], Bool)
legalMenuGiven snapshot@(Snapshot.MkSnapshot {Snapshot.state = gs}) pid =
  let -- CR 305.3, the one conjunct of CR 116.2a's window that CR 702.8a does NOT
      -- lift (Dryad Arbor's ruling), so it is asked here, per PLAYER, while the
      -- phase and the empty stack are asked per CARD in landTimingOk below.
      canPlayLand = PlayerEffect.landDropOpen rows pid gs
      -- CR 305.1 / 116.2a: the rest of the window, per card
      -- (Cast.landTimingOk), on the face this play would put onto the
      -- battlefield (CR 712.9). A card played as a copy is played as none of
      -- its own, so its timing is the copy's, already asked by
      -- Cast.playAsCopyCandidates.
      landTimingOk (oid, mName, asCopy) = asCopy || Cast.landTimingOk (Cast.playedRows rows pid oid mName gs) pid oid (fmap (Game.resolveFace mName) (Game.cardOf oid gs)) (Cast.asPlayed oid mName gs)
      lands =
        if canPlayLand
          then
            ( do
                play@(oid, mName, _) <- landPlays offBoard rows pid gs
                Monad.guard (landTimingOk play)
                pure (Action.Play oid mName)
            )
          else []
      -- CR 709.3: one action per castable HALF, so choosing a half is choosing
      -- an action and the engine never asks which one. CR 702.37d adds one more
      -- per half with morph.
      spells = fmap (\(oid, name, facing) -> Action.Cast oid name facing) (Cast.castableSpellsGiven (Snapshot.printedPlayerRows snapshot) rows (Cast.sharedBoard grants pcs castSupply gs) pid gs)
      -- CR 201.4 / 601.3: one action per card and permission to play it as another
      -- card, the name asked once it is taken (Cast.castAsAnother).
      spellsNamed = fmap (\(oid, src, _, _) -> Action.CastAsAnother oid src) (Cast.namedCopyOffers rows pid gs)
      -- CR 116.2b / 702.37e: ungated by phase or by an empty stack. One action
      -- per procedure (CR 701.40c): a manifested morph card may be turned face
      -- up by either rule's.
      turnUps = fmap (uncurry Action.TurnFaceUp) (FaceDown.turnableFaceUp pid gs)
      -- CR 116.2m / 709.5e: sorcery timing, asked inside Room.canUnlock. One
      -- action per door, so the player chooses which.
      unlocks = fmap (uncurry Action.Unlock) (Room.unlockable pid gs)
      -- CR 116.2e: any time they have priority. The card's "any time you could
      -- cast an instant" is deliberately not asked: no casting permission or
      -- restriction is consulted.
      discards = fmap Action.DiscardFromHand (discardableCards pid gs)
      -- CR 116.2d: any time they have priority. One action per named ability
      -- rather than per permanent, the rule's subject being "the effect from
      -- that ability".
      ignores = fmap (uncurry Action.Ignore) (Ignore.ignorable pid gs)
      -- CR 116.2c: any time they have priority. One action per resolution, not
      -- per stored effect or per source: Gliding Licid's one sentence is one
      -- action over its four stored effects, and each of Nafs Asp's hits on one
      -- player is an action of its own.
      endings = fmap (uncurry Action.EndEffect) (EndEffect.endable pid gs)
      -- CR 307.5: Talon Gates' special action, on sorcery timing, repeatable.
      sorcerySpeedActions = fmap Action.PerformAsASorcery (sorcerySpeedGrants pid gs)
      -- Lazier Goblin's ruling: sorcery timing, asked inside Motivate.canMotivate.
      motivations = fmap Action.Motivate (Motivate.motivatable pid gs)
      -- Super haste: the declare attackers step, asked inside SuperHaste.canEnter.
      superHastes = fmap Action.SuperHaste (SuperHaste.enterable offBoard pid gs)
      -- CR 116.2c again: one action per stored offer, repeatable unless Uses.Once.
      laterPayments = fmap (uncurry Action.MakeLaterPayment) (LaterPayment.payable pid gs)
      -- CR 116.2c again, with the timing restriction that rule leaves room for:
      -- Channel's "any time you could activate a mana ability" is CR 605.3a's
      -- windows, this one and Cost.payManaWindowThen's. Only a timing
      -- restriction, so a prohibition on activating abilities has no say here.
      lifeForMana = fmap (uncurry Action.PayLifeForMana) (Cost.lifeForManaOffers rows pid gs)
      -- CR 116.2k / 702.170a: sorcery timing, asked inside Plot.canPlot.
      plots = fmap (uncurry Action.Plot) (Plot.plottable snapshot pid)
      -- CR 116.2h / 702.143a: any time they have priority during their turn,
      -- asked inside Foretell.canForetell.
      foretells = fmap Action.Foretell (Foretell.foretellable offBoard pid gs)
      -- CR 116.2f / 702.62a: whenever they could begin to cast the card, asked
      -- inside Suspend.canSuspend.
      suspends = fmap Action.Suspend (Suspend.suspendable offBoard pid gs)
      -- CR 116.2g / 702.139a: sorcery timing, once per game for each, both asked
      -- inside Companion.takeable.
      companions = fmap (Action.PutCompanionIntoHand . Companion.Type.card) (Companion.takeable pid gs)
      -- CR 116.2i / 901.9: asked inside Planechase.canRoll.
      planarRolls = if Planechase.canRoll pid gs then [Action.RollPlanarDie] else []
      -- Pippa, Duchess of Dice's ruling: a die-roll modifier's reroll taken on
      -- a Die creature by its controller (CR 109.5) while the modifier's budget
      -- and cost allow, the gate Parun.Engine.Resolve.Effect's throwSettled
      -- puts to an offer inside a roll.
      --
      -- Implementation-defined: CR 116.2 does not list it, so it is no special
      -- action; like one it uses no stack and the player keeps priority.
      shownDieRerolls =
        ListUtils.nubOrd
          (fmap (\(stated, _, die, _) -> Action.RerollShownDie stated die) (filter (\(stated, offer, _, _) -> (Projection.controllerOf stated gs == Just pid) && Dice.withinLimit gs pid (Just stated) offer && Foldable.all (\cost -> Cost.canPay (PaymentSubject.ForNeither Nothing (ManaNarrowing.resolvingFrom stated)) pid stated cost gs) (ModifiedRoll.cost offer)) (Dice.shownDieRerolls gs)))
      -- CR 116.2j / 702.106c: any time they have priority, CR 116.2b's window.
      conspiracies = fmap Action.TurnConspiracyFaceUp (Conspiracy.turnable pid gs)
      -- The control-grant walk and the whole-board projection are taken once
      -- and threaded into every gate below: per object they would be repeated
      -- at a boundary the priority loop reaches on every pass. The caller takes
      -- them (legalMenuGiven), so consecutive grants can share one. No test
      -- asserts that sharing, by choice.
      grants = Snapshot.grants snapshot
      pcs = Snapshot.projected snapshot
      offBoard = Snapshot.offBoard snapshot
      -- One mana-source sweep of each kind for the whole enumeration, neither
      -- depending on which ability is being gated. Two sweeps, because the
      -- questions differ: `manaSources` is CR 605.3a's offer, every source that
      -- could be tapped right now, and `supplySources` what the supply walk can
      -- count (Cost.supplyManaSourcesGiven). Neither contains the other, and
      -- the cost gate must take the supply list: the offer list would drop the
      -- demand-carrying options Mana.payableResolutionsGiven weighs and count a
      -- source its own payment could not reach.
      manaSources = Cost.activationManaSourcesGiven snapshot pid
      supplySources = Cost.supplyManaSourcesGiven snapshot pid
      -- The same supply list is each cast's own wherever CR 601.2a's move
      -- leaves it as it is (Cast.castableUnderHeld).
      castSupply = if Cost.castMoveQuiet snapshot pid then Just supplySources else Nothing
      -- One set of base target pools for the whole enumeration: CR 115's
      -- candidate set for a Pool is a function of `gs` alone. Lazy per pool.
      pools = Target.poolsOf snapshot
      -- ONE gather of this player's CR 613.10 rows for every group of the menu
      -- that reads them on `gs`.
      rows = Snapshot.playerRowsOf snapshot pid
      activations =
        let forObject oid =
              fmap (Action.Activate oid) (filter (Activatable.activatableGiven pools supplySources pid oid) (Activatable.abilitiesForGiven pcs (Snapshot.offBoard snapshot) oid gs))
         in Foldable.concatMap forObject (Activatable.activationSourcesGiven rows grants pcs pid gs)
      -- CR 605.3a's first window: Activatable.activatableGiven refuses a mana
      -- ability outright (CR 605.3b), so the list above cannot serve it.
      --
      -- Cost.activationManaSourcesGiven is the whole gate, and the same list
      -- serves CR 605.3a's other two windows (Cost.payMana). Cost.tapForMana
      -- picks among exactly the options it admitted, so the offer and the
      -- payment cannot disagree, and a source that cannot pay again is refused,
      -- so no offer can be taken forever (data/scenarios/mana's "CR 605.3a the
      -- menu carries one activation per untapped source").
      manaAbilityActivations = fmap Action.ActivateManaAbility manaSources
      groups = [lands, spells, spellsNamed, turnUps, unlocks, discards, ignores, endings, laterPayments, sorcerySpeedActions, motivations, superHastes, lifeForMana, plots, foretells, suspends, companions, planarRolls, conspiracies, shownDieRerolls, activations, manaAbilityActivations]
      -- The same groups, cheapest first: only their emptiness is read.
      probed = lands : manaAbilityActivations : groups
   in (Action.Pass : Foldable.concat groups, not (Foldable.all Foldable.null probed))

-- | The actions of `offered` passing priority may give up: legal now, with the
-- stack empty, and not in the next step of this turn that grants priority,
-- which an all-pass moves to (CR 117.4, 500.2). Asked of the same board in that
-- step, so a step's own gate is read as legalActions reads it. With the stack
-- non-empty nothing lapses, since the step goes on (CR 117.4), nor in a step
-- granting no priority (CR 502.4), where nothing is offered.
--
-- Implementation-defined: past the turn's last step granting priority, nothing
-- is said to lapse, the next turn's state being unknown.
lapsing :: PlayerId.PlayerId -> GameState.GameState -> [Action.Action] -> Set.Set Action.Action
lapsing pid gs offered =
  let registers = GameState.turn gs
      later = Seq.dropWhileL (not . Turn.grantsPriority) (TurnRegisters.remaining registers)
   in case Seq.viewl later of
        next :< rest
          | Turn.grantsPriority (TurnRegisters.phase registers),
            Foldable.null (TurnRegisters.stack registers) ->
              let there = Set.fromList (legalActions pid gs {GameState.turn = registers {TurnRegisters.phase = next, TurnRegisters.remaining = rest}})
               in Set.fromList (filter (\x -> Set.notMember x there) offered)
        _ -> Set.empty
