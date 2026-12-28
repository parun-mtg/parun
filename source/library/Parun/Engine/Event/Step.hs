{-# LANGUAGE Safe #-}

-- Helpers of the CR 616.1 loop's step: which rows are offered and what a
-- chosen rewrite leaves behind it.
module Parun.Engine.Event.Step where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Event.CommandZone as CommandZone
import qualified Parun.Engine.Event.Counters as Counters
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.Effect as Effect.Type
import qualified Parun.Types.EnteringTogether as EnteringTogether
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility.Type
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermanentCandidate as PermanentCandidate
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

-- The candidates `loop` offers this event, on the right: every applicable row,
-- minus CR 614.5's already-applied set and the exclusions below. `affecting` is
-- Replacement.applicable's.
--
-- On the left, the rows withheld because the batch already spent them on this
-- source and recipient: an optional row its controller let through
-- (Replacement.declinedEarlier), and a ceiling used up (Replacement.ceilingLeft
-- at 0: Battletide Alchemist's "yes", Hedron-Field Purists). Each has had its CR
-- 614.5 opportunity on this event, so `loop` records it as applied and a part
-- moved off later carries it. The other exclusions record nothing: `unused` is
-- that record already; a sibling (CR 614.12) and a row with no card component
-- left (CR 731.3e) never reach the event; and a share of 0 (CR 615.7,
-- Replacement.allocatedOut) means the countdown's whole remainder went to other
-- events (Replacement.askAllocation spends all of a share), leaving none for a
-- part moved off; what those events leave of it comes back (Deal.reopened). Proved by the scenarios
-- battletide-alchemist-declined-earlier-stays-applied-to-a-part-moved-onto-an-unhit-player,
-- battletide-alchemist-exhausted-earlier-stays-applied-to-a-part-moved-onto-an-unhit-player
-- and hedron-field-purists-spent-earlier-stay-applied-to-a-part-moved-onto-an-unhit-creature.
freshCandidates :: [Projection.AffectingRow] -> Maybe GameState.GameState -> GameState.GameState -> Set.Set ObjectId.ObjectId -> Replacement.Allowances -> Set.Set CandidateId.CandidateId -> Replacement.Tally -> CommandZone.ComponentSplit -> ProposedEvent.ProposedEvent -> ([ReplacementCandidate.ReplacementCandidate], [ReplacementCandidate.ReplacementCandidate])
freshCandidates affecting asOf gs batch allowances applied prevented split event =
  -- From scratch each iteration: collect against the CURRENT state (or, for a
  -- CR 608.2f batch, the state the batch began in), minus CR 614.5's
  -- already-applied set, and the rows spent on the event a running drain's
  -- effects replace (Scratch.spentReplacements). Re-collecting is what makes CR
  -- 616.2 work.
  let spent = Scratch.spentReplacements (GameState.scratch gs)
      unused candidate = not (Set.member (ReplacementCandidate.identity candidate) applied || Set.member (ReplacementCandidate.identity candidate) spent)
      -- CR 614.12: a permanent entering BESIDE this event's subject contributes
      -- nothing. The rule settles which effects apply from "continuous effects
      -- that already exist and would apply to the permanent", and a sibling's
      -- static abilities do not already exist -- they begin to apply once it is on
      -- the battlefield, which is the moment this event happens too. The subject's
      -- OWN abilities are untouched, because `batch` never holds it (see
      -- applyReplacementsIn).
      --
      -- Filtered by SOURCE, which reaches only the permanent segment of `collect`:
      -- a floating row's source is a spell or ability that has already changed
      -- zones and taken a new id, so no id in a batch of entering permanents can
      -- name one.
      --
      -- THE ONLY SEAM the exclusion is enforced at for a permanent's entering
      -- counters, which used to reach it a second time through the counter
      -- funnel: those counters are settled by rows offered against WouldEnter
      -- here (see addEnteringCounters), so a sibling's Corpsejack Menace is
      -- filtered out once, in this loop. data/scenarios/replacement's "CR
      -- 614.12 a Corpsejack Menace reanimated beside a modular creature doubles
      -- nothing" is the proof.
      notSibling candidate = not (Set.member (ReplacementCandidate.source candidate) batch)
      -- CR 731.3e: once every card component is split off, a row reaching only
      -- them has nothing left to move.
      cardsLeft candidate = Map.null split || not (Foldable.all (\x -> Map.member x split) (cardPrintings gs event) && Replacement.cardComponentsOnly asOf gs event candidate)
      answered candidate = Replacement.declinedEarlier prevented candidate event || Replacement.ceilingLeft gs prevented candidate event == Just 0
      (closed, open) = List.partition answered (filter (\candidate -> unused candidate && notSibling candidate && cardsLeft candidate && not (Replacement.allocatedOut allowances candidate)) (Replacement.applicable affecting asOf gs event))
   in -- Not recorded as applied, unlike `closed`: a row passed over here has not
      -- had its CR 614.5 opportunity, and may yet meet the damage elsewhere.
      (closed, Replacement.withoutPassedOver gs prevented event open)

-- CR 616.1 / 608.2f: one action creating through several createTokens calls
-- (Event.together) is one event with one order, so of the rows the player
-- already ordered for it only the earliest is offered, beside any row new to
-- it. Every row, outside such an action. Proved by the scenario
-- mirrormind-crowns-on-two-creatures-are-ordered-once-for-multiversal-incursion-s-copies.
inCreationOrder :: GameState.GameState -> ProposedEvent.ProposedEvent -> [ReplacementCandidate.ReplacementCandidate] -> [ReplacementCandidate.ReplacementCandidate]
inCreationOrder gs event bucket = case event of
  ProposedEvent.WouldCreateTokens _ pid _ ->
    let position candidate = Seq.elemIndexL (ReplacementCandidate.identity candidate) (Replacement.creationOrder pid gs)
        earliest = Maybe.listToMaybe (List.sort (Maybe.mapMaybe position bucket))
     in filter (maybe True ((== earliest) . Just) . position) bucket
  _ -> bucket

-- CR 616.1: record the row a player applies to a token creation inside a CR
-- 608.2f action, in the order applied (inCreationOrder).
noteCreationOrder :: ProposedEvent.ProposedEvent -> ReplacementCandidate.ReplacementCandidate -> Game.Type.Game ()
noteCreationOrder event candidate = case event of
  ProposedEvent.WouldCreateTokens _ pid _ ->
    let row = ReplacementCandidate.identity candidate
        after ordered = if Foldable.elem row ordered then ordered else ordered |> row
        note open = open {EnteringTogether.creationOrder = Map.alter (Just . after . Maybe.fromMaybe Seq.empty) pid (EnteringTogether.creationOrder open)}
     in State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.enteringTogether = fmap note (Scratch.enteringTogether (GameState.scratch g))}})
  _ -> pure ()

-- CR 731.3e: the printings of the card components of the merged permanent a zone
-- change moves, which a row reaching only cards splits off. Empty for any other
-- event or object.
cardPrintings :: GameState.GameState -> ProposedEvent.ProposedEvent -> [PrintingId.PrintingId]
cardPrintings gs event = case event of
  ProposedEvent.WouldChangeZone zc _ _ _ ->
    do
      obj <- Maybe.maybeToList (Game.lookupObject (ZoneChange.object zc) gs)
      component <- Foldable.toList (Game.componentsOf (Object.source obj))
      Monad.guard (not (Game.componentIsToken component))
      pure (Game.printingOfComponent component)
  _ -> []

-- The covered half of a split, rejoined with its residue when the cover moved it
-- nowhere: same recipient and every other field but the amount, so the one event
-- Replacement.oneEventPerRecipient would make of them. Nothing otherwise.
rejoinUnmoved :: ProposedEvent.ProposedEvent -> ProposedEvent.ProposedEvent -> Maybe ProposedEvent.ProposedEvent
rejoinUnmoved covered rest = case (covered, rest) of
  (ProposedEvent.WouldDealDamage front, ProposedEvent.WouldDealDamage residue)
    | front {DamageEvent.amount = 0} == residue {DamageEvent.amount = 0} ->
        Just (ProposedEvent.WouldDealDamage front {DamageEvent.amount = DamageEvent.amount front + DamageEvent.amount residue})
  _ -> Nothing

-- CR 607.2b's link, read OUTSIDE `apply` from the event before and after --
-- `preventionBy`'s posture above, for its reason: no arm of that fold has to
-- report anything, so none can forget to. A rewrite that moved a proposed zone
-- change's destination INTO exile is the "replacement event caused by" the row's
-- own object that the rule links to, so the arriving card is that object's and
-- not the resolving ability's, which CR 607.2a's "as a result of an instruction
-- to exile them in the first ability" already excludes it from.
--
-- A later rewrite that moves the destination back OUT of exile clears the link:
-- no card arrives in exile for the rule to speak of. One that leaves an
-- already-exile destination alone changes nothing, since the earlier row is
-- still what caused the exile. Neither of those two arms is proven: beside Rest
-- in Peace, Yawgmoth's Testament's row watching exile reaches the first, and Whip
-- of Erebos's, naming no destination, the second, but no test reads the link
-- after either.
--
-- CR 903.9b's offer is not a second way to reach them either: it only ever moves
-- a destination of hand or library into the command zone, never into or out of
-- exile.
--
-- No case on effect identity: the question is a proposed event's destination
-- ZONE, and the answer is the row's source object.
exiledByAfter :: ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> ProposedEvent.ProposedEvent -> Maybe ObjectId.ObjectId -> Maybe ObjectId.ObjectId
exiledByAfter candidate before after exiledBy =
  case (fmap ZoneChange.to (Replacement.asZoneChange before), fmap ZoneChange.to (Replacement.asZoneChange after)) of
    (Just old, Just new)
      | new == Zone.Exile, old /= Zone.Exile -> Just (ReplacementCandidate.source candidate)
      | new /= Zone.Exile -> Nothing
    _ -> exiledBy

-- CR 122.1 / 614.1a: the counters the object arrives with, each with who puts
-- it. A row that moved the destination replaces the tally with its own, so
-- counters stated for one destination never follow the object to another; a row
-- that left the destination alone (a declined CR 614.1a "may" included) leaves
-- the tally alone. data/scenarios' goliath-daydreamer-exiles-an-instant pair of
-- casts proves the first arm; no board reaches a second redirect.
--
-- CR 608.2h: the amounts are evaluated once, as the row applies, in the row's
-- Context (CR 109.5). The putter is the row's controller, else the owner.
arrivingAfter :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> ProposedEvent.ProposedEvent -> Counters.Arriving -> Counters.Arriving
arrivingAfter gs candidate before after arriving =
  case (Replacement.asZoneChange before, fmap ZoneChange.to (Replacement.asZoneChange after)) of
    (Just zc, Just new) | new /= ZoneChange.to zc -> Maybe.fromMaybe [] $ do
      let oid = ZoneChange.departed zc
      putter <- Foldable.asum [ReplacementCandidate.controller candidate, fmap Object.owner (Game.lookupObject oid gs)]
      WithCounters.MkWithCounters counters <- Counters.arrivalCounters candidate
      pure
        ( do
            (kind, quantity) <- Map.toList counters
            n <- Maybe.maybeToList (Quantity.evaluate (Projection.viewWithLastKnown oid gs) (Replacement.candidateContext gs candidate) gs oid quantity)
            pure (CounterCause.ByEffect putter, kind, Integer.toNaturalSaturating n)
        )
    _ -> arriving

-- CR 701.24: did the row that just applied say to shuffle? Read off the
-- candidate rather than off the event, unlike `exiledByAfter` above, because a
-- shuffle leaves no mark on the proposed event for a before/after diff to find.
--
-- Once True, always True: an accumulator, so a second redirect that names no
-- shuffle cannot take back the first one's. CR 701.24c is why -- the library is
-- shuffled even once the object has been moved elsewhere.
--
-- A CLASSIFICATION of the row, not a test of which card it came from. One arm
-- per constructor and no wildcard, `Replacement.readsApplier`'s discipline: a
-- wildcard answering False would let an author who teaches a new arm to carry a
-- shuffle get a silent no-op instead of a build failure.
shufflesAfter :: ReplacementCandidate.ReplacementCandidate -> Bool
shufflesAfter candidate = case ReplacementCandidate.effect candidate of
  ReplacementEffect.ZoneChangeR zoneChangeR -> ZoneChangeR.shuffling zoneChangeR
  ReplacementEffect.EntryR {} -> False
  ReplacementEffect.DamageR {} -> False
  ReplacementEffect.DestructionR _ -> False
  ReplacementEffect.CounterR {} -> False
  ReplacementEffect.TokenR {} -> False
  ReplacementEffect.TurnUpR {} -> False
  ReplacementEffect.AttachR {} -> False
  ReplacementEffect.TransformR {} -> False
  ReplacementEffect.SetInMotionR {} -> False
  ReplacementEffect.UntapR _ -> False
  ReplacementEffect.LifeLossR {} -> False
  ReplacementEffect.LifeGainR {} -> False
  ReplacementEffect.CounterLossR {} -> False
  ReplacementEffect.DrawR {} -> False
  ReplacementEffect.DrawCountR {} -> False
  ReplacementEffect.InstructionR {} -> False
  ReplacementEffect.DieRollR {} -> False
  ReplacementEffect.PerformerR {} -> False
  ReplacementEffect.ManaR {} -> False
  ReplacementEffect.GameLossR {} -> False
  ReplacementEffect.CounteringR {} -> False
  ReplacementEffect.PlaneswalkR {} -> False
  ReplacementEffect.PhaseR _ -> False

-- CR 615.12: apply one chosen PREVENTION effect to damage that can't be
-- prevented. The event comes back undiminished -- "those effects won't prevent
-- any damage" -- and what each arm below does is only the rule's middle clause,
-- "any additional effects they have will take place".
--
-- Separate from `apply` rather than a flag threaded through it, because the two
-- answer different questions: `apply`'s arms say what a rewrite DOES, and CR
-- 615.12 is a fact about the (effect, event) pair that stops the rewrite
-- happening at all. Only what survives the rule is here.
--
-- No `consume` and no `setShield` in any arm, which is CR 615.12's last sentence:
-- "existing damage prevention shields won't be reduced by damage that can't be
-- prevented". A use count is skipped with it, but for a CR 614.15
-- self-replacement: its one event is this one, and it stands as no shield for the
-- next. The scenario power-leak-leaves-no-shield-when-damage-cant-be-prevented
-- proves it.
--
-- One arm per DamageRewrite constructor, `apply`'s discipline for `apply`'s
-- reason: a new prevention rewrite carrying an additional effect must break the
-- build here rather than silently losing it. The three that `Replacement.prevents`
-- refuses are unreachable, since `Replacement.inertPrevention` answers Just only
-- for a rewrite that prevents.
applyInertly :: ReplacementCandidate.ReplacementCandidate -> DamageRewrite.DamageRewrite (Effect.Type.Effect Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card)) -> ProposedEvent.ProposedEvent -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent)
applyInertly candidate rewrite event = do
  Monad.when (ReplacementCandidate.origin candidate == ReplacementOrigin.SelfReplacement) (Replacement.consume (ReplacementCandidate.identity candidate))
  case rewrite of
    -- CR 122.1c's counter comes off here as well, once the batch is settled
    -- (Replacement.shieldsApplied).
    DamageRewrite.PreventRemovingShieldCounter -> pure ()
    -- Rock Hydra's ruling: "you still remove a +1/+1 counter from it for each 1
    -- damage dealt". `removeCounters` stops at the counters there are.
    DamageRewrite.PreventRemovingCounters kind -> case event of
      ProposedEvent.WouldDealDamage de -> Counters.removeCounters (ReplacementCandidate.controller candidate) (ReplacementCandidate.source candidate) kind (DamageEvent.amount de)
      _ -> pure ()
    -- CR 615.7's countdown shield has no additional effect of its own; its
    -- remaining amount is exactly the "existing damage prevention shield" the
    -- rule's last sentence protects.
    DamageRewrite.PreventNext _ -> pure ()
    -- CR 615.10's static shield stores nothing and carries no additional effect
    -- of its own either; a CR 615.5 rider printed beside it rides the CANDIDATE,
    -- as Fog's does below.
    DamageRewrite.PreventAllBut _ -> pure ()
    -- CR 702.64a's ceiling stores nothing either, for the arm above's reason.
    DamageRewrite.PreventUpTo _ _ -> pure ()
    -- Gisela's half stores nothing and carries no additional effect either.
    DamageRewrite.PreventHalf _ -> pure ()
    -- Fog's blanket prevention likewise carries nothing beyond the prevention:
    -- CR 615.5's authored rider rides on the CANDIDATE rather than on the
    -- rewrite, so it is `loop`'s business above -- which queues it through
    -- `preventionBy` -- and not this fold's. Phantom Tiger's counter comes off
    -- that way rather than here.
    DamageRewrite.PreventAll -> pure ()
    -- Unreachable: `Replacement.prevents` refuses these three, so no inert
    -- application ever reaches them. CR 614.1a's replacements are not preventions
    -- and are applied in full to unpreventable damage.
    DamageRewrite.Scale _ -> pure ()
    DamageRewrite.Redirect _ -> pure ()
    DamageRewrite.RedirectNext _ _ -> pure ()
    DamageRewrite.RedirectMatching _ -> pure ()
    DamageRewrite.RunEffects _ _ -> pure ()
    DamageRewrite.TurnFaceUp -> pure ()
    DamageRewrite.AlsoToSourceController -> pure ()
    DamageRewrite.HealSourceFirst -> pure ()
  pure (Just event)

-- CR 614.5: the rows a replacement's own new events are not offered to -- those
-- already applied to the event it replaced, and itself.
spentWith :: ReplacementCandidate.ReplacementCandidate -> Set.Set CandidateId.CandidateId -> Set.Set CandidateId.CandidateId
spentWith candidate = Set.insert (ReplacementCandidate.identity candidate)

-- CR 614.5 across a copy made as an object enters or is turned face up. The
-- abilities it brings are new effects, each with its own opportunity (CR 707.5,
-- 708.11), even one equal by value to a row of the object's own that already
-- applied or was declined: The Mimeoplasm copying a The Mimeoplasm, a Clone an
-- uncopied Clone. CandidateId names a row by its value, so a copy leaves the
-- object's own rows unspent, whosever row made it, `before` and `after` being
-- the boards around its application.
--
-- The object's own row counts only where applying it changed the copy or what is
-- in exile: a copy of the same thing over again leaves the same offer as before,
-- and spending it there is what ends an answerer that always picks the same
-- object. Another object's row is spent as it applies, so it needs no such
-- bound.
--
-- A copy brings no abilities to an object whose text box an exchange replaced:
-- layer 3 applies over the copy (CR 612.5, 613.1c), so its rows are the ones it
-- had, and none gets a second opportunity.
--
-- The scenarios copy/cr-607-5-the-mimeoplasm-entering-as-another-copies-again-from-new-exiles
-- and copy/cr-614-5-a-* prove it, and entry-replacement/cr-614-5-deadpool-* the
-- exchange.
spentUnlessCopied :: GameState.GameState -> GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Set.Set CandidateId.CandidateId -> Set.Set CandidateId.CandidateId
spentUnlessCopied before after candidate event applied =
  let -- The stored copies included, a copy with a duration being one.
      copyOn gs oid = Game.lookupLayerOne oid gs >>= Game.copyStampOf
      copied oid
        | not (Replacement.copiesSubject (ReplacementCandidate.effect candidate)) || Maybe.isJust (Game.textBoxOn oid after) = False
        | ReplacementCandidate.source candidate == oid = copyOn before oid /= copyOn after oid || GameState.exile before /= GameState.exile after
        | otherwise = Maybe.isJust (copyOn after oid)
      ownRow oid identity = case identity of
        CandidateId.OfPermanent row -> PermanentCandidate.source row == oid
        CandidateId.OfFloating _ -> False
      subject = case event of
        ProposedEvent.WouldEnter oid -> Just oid
        ProposedEvent.WouldTurnFaceUp oid _ -> Just oid
        _ -> Nothing
      spent = spentWith candidate applied
   in case subject of
        Just oid | copied oid -> Set.filter (not . ownRow oid) spent
        _ -> spent
