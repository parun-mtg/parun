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
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

-- The candidates `loop` offers this event, on the right: every applicable row,
-- minus CR 614.5's already-applied set and the exclusions below.
--
-- On the left, the rows withheld because the batch already spent them on this
-- source and recipient: an optional row its controller let through, and a
-- ceiling used up. Each has had its CR 614.5 opportunity on this event, so
-- `loop` records it as applied and a part moved off later carries it. The other
-- exclusions record nothing: `unused` is that record already; a sibling (CR
-- 614.12) and a row with no card component left (CR 731.3e) never reach the
-- event; and a share of 0 (CR 615.7) means the countdown's whole remainder went
-- to other events, and what those leave of it comes back (Deal.reopened).
-- (battletide-alchemist-declined-earlier-stays-applied-to-a-part-moved-onto-an-unhit-player,
-- hedron-field-purists-spent-earlier-stay-applied-to-a-part-moved-onto-an-unhit-creature)
freshCandidates :: [Projection.AffectingRow] -> Maybe GameState.GameState -> GameState.GameState -> Set.Set ObjectId.ObjectId -> Replacement.Allowances -> Set.Set CandidateId.CandidateId -> Replacement.Tally -> CommandZone.ComponentSplit -> ProposedEvent.ProposedEvent -> ([ReplacementCandidate.ReplacementCandidate], [ReplacementCandidate.ReplacementCandidate])
freshCandidates affecting asOf gs batch allowances applied prevented split event =
  -- From scratch each iteration, against the CURRENT state (or, for a CR
  -- 608.2f batch, the state the batch began in): re-collecting is what makes CR
  -- 616.2 work. CR 614.5's exclusions include the rows spent on the event a
  -- running drain's effects replace.
  let spent = Scratch.spentReplacements (GameState.scratch gs)
      unused candidate = not (Set.member (ReplacementCandidate.identity candidate) applied || Set.member (ReplacementCandidate.identity candidate) spent)
      -- CR 614.12: a permanent entering BESIDE this event's subject contributes
      -- nothing. The subject's OWN abilities are untouched, because `batch`
      -- never holds it.
      --
      -- Filtered by SOURCE, which reaches only the permanent segment of
      -- `collect`: a floating row's source is a spell or ability with a new id.
      --
      -- The only seam the exclusion is enforced at for a permanent's entering
      -- counters. (data/scenarios/replacement's "CR 614.12 a Corpsejack Menace
      -- reanimated beside a modular creature doubles nothing")
      notSibling candidate = not (Set.member (ReplacementCandidate.source candidate) batch)
      -- CR 731.3e: with every card component split off, a row reaching only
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
-- it. Every row, outside such an action.
-- (mirrormind-crowns-on-two-creatures-are-ordered-once-for-multiversal-incursion-s-copies)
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
-- change moves, which a row reaching only cards splits off.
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
-- nowhere: every field but the amount and the recipient's tag the same. The
-- scenario
-- harms-way-back-onto-an-attacked-animated-planeswalker-takes-torbran-once-harms-way-first
-- proves the tag.
rejoinUnmoved :: ProposedEvent.ProposedEvent -> ProposedEvent.ProposedEvent -> Maybe ProposedEvent.ProposedEvent
rejoinUnmoved covered rest = case (covered, rest) of
  (ProposedEvent.WouldDealDamage front, ProposedEvent.WouldDealDamage residue)
    | Recipient.sameReferent (DamageEvent.target front) (DamageEvent.target residue),
      front {DamageEvent.amount = 0, DamageEvent.target = DamageEvent.target residue} == residue {DamageEvent.amount = 0} ->
        Just (ProposedEvent.WouldDealDamage residue {DamageEvent.amount = DamageEvent.amount front + DamageEvent.amount residue})
  _ -> Nothing

-- CR 607.2b's link, read OUTSIDE `apply` from the event before and after, so no
-- arm of that fold can forget to report it. A rewrite that moved a proposed
-- zone change's destination INTO exile links the arriving card to the row's own
-- object, not to the resolving ability (CR 607.2a).
--
-- A later rewrite that moves the destination back OUT of exile clears the link;
-- one that leaves an already-exile destination alone changes nothing. No test
-- reads the link after either.
exiledByAfter :: ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> ProposedEvent.ProposedEvent -> Maybe ObjectId.ObjectId -> Maybe ObjectId.ObjectId
exiledByAfter candidate before after exiledBy =
  case (fmap ZoneChange.to (Replacement.asZoneChange before), fmap ZoneChange.to (Replacement.asZoneChange after)) of
    (Just old, Just new)
      | new == Zone.Exile, old /= Zone.Exile -> Just (ReplacementCandidate.source candidate)
      | new /= Zone.Exile -> Nothing
    _ -> exiledBy

-- CR 122.1 / 614.1a: the counters the object arrives with, each with who puts
-- it. A row that moved the destination replaces the tally with its own, so
-- counters stated for one destination never follow the object to another.
-- (data/scenarios' goliath-daydreamer-exiles-an-instant pair of casts)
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

-- CR 701.24: did the row that just applied say to shuffle?
--
-- Once True, always True (CR 701.24c): a second redirect that names no shuffle
-- cannot take back the first one's.
--
-- No wildcard, so that a new arm carrying a shuffle fails the build.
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
  ReplacementEffect.BonusR {} -> False
  ReplacementEffect.GameLossR {} -> False
  ReplacementEffect.CounteringR {} -> False
  ReplacementEffect.PlaneswalkR {} -> False
  ReplacementEffect.PhaseR _ -> False

-- CR 615.12: apply one chosen PREVENTION effect to damage that can't be
-- prevented. The event comes back undiminished, and each arm does only the
-- rule's "additional effects".
--
-- No `consume` and no `setShield` in any arm (CR 615.12's last sentence), but
-- for a CR 614.15 self-replacement: its one event is this one.
-- (power-leak-leaves-no-shield-when-damage-cant-be-prevented)
--
-- No wildcard, so that a new prevention rewrite carrying an additional effect
-- breaks the build here.
applyInertly :: ReplacementCandidate.ReplacementCandidate -> DamageRewrite.DamageRewrite (Effect.Type.Effect Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card)) -> ProposedEvent.ProposedEvent -> Game.Type.Game (Maybe ProposedEvent.ProposedEvent)
applyInertly candidate rewrite event = do
  Monad.when (ReplacementCandidate.origin candidate == ReplacementOrigin.SelfReplacement) (Replacement.consume (ReplacementCandidate.identity candidate))
  case rewrite of
    -- CR 122.1c's counter comes off once the batch is settled
    -- (Replacement.shieldsApplied).
    DamageRewrite.PreventRemovingShieldCounter -> pure ()
    -- Rock Hydra's ruling.
    DamageRewrite.PreventRemovingCounters kind -> case event of
      ProposedEvent.WouldDealDamage de -> Counters.removeCounters (ReplacementCandidate.controller candidate) (ReplacementCandidate.source candidate) kind (DamageEvent.amount de)
      _ -> pure ()
    -- CR 615.7: the shield's remaining amount stands.
    DamageRewrite.PreventNext _ -> pure ()
    -- CR 615.10. A CR 615.5 rider printed beside it rides the CANDIDATE.
    DamageRewrite.PreventAllBut _ -> pure ()
    -- CR 702.64a.
    DamageRewrite.PreventUpTo {} -> pure ()
    DamageRewrite.PreventHalf _ -> pure ()
    -- CR 615.5's rider rides on the CANDIDATE, not the rewrite, so `loop` queues
    -- it.
    DamageRewrite.PreventAll -> pure ()
    -- Unreachable: `Replacement.prevents` refuses these. CR 614.1a's replacements
    -- are applied in full to unpreventable damage.
    DamageRewrite.Scale _ -> pure ()
    DamageRewrite.Redirect _ -> pure ()
    DamageRewrite.RedirectNext _ _ -> pure ()
    DamageRewrite.RedirectMatching _ -> pure ()
    DamageRewrite.RunEffects _ _ -> pure ()
    DamageRewrite.TurnFaceUp -> pure ()
    DamageRewrite.AlsoToSourceController -> pure ()
    DamageRewrite.AddDieRoll _ -> pure ()
    DamageRewrite.HealSourceFirst -> pure ()
  pure (Just event)

-- CR 614.5: the rows a replacement's own new events are not offered to.
spentWith :: ReplacementCandidate.ReplacementCandidate -> Set.Set CandidateId.CandidateId -> Set.Set CandidateId.CandidateId
spentWith candidate = Set.insert (ReplacementCandidate.identity candidate)

-- CR 614.5 across a copy made as an object enters or is turned face up. The
-- abilities it brings are new effects, each with its own opportunity (CR 707.5,
-- 708.11), even one equal by value to a row of the object's own that already
-- applied or was declined. CandidateId names a row by its value, so a copy
-- leaves the object's own rows unspent, whosever row made it, `before` and
-- `after` being the boards around its application.
--
-- The object's own row counts only where applying it changed the copy or what
-- is in exile: otherwise the same offer comes back, and spending the row there
-- is what ends an answerer that always picks the same object. Another object's
-- row is spent as it applies.
--
-- A row the copy keeps as "this ability" (Replacement.keepsItself) is no new
-- effect, and stays spent.
-- (copy/cr-614-5-the-zabulous-cosplayer-entering-picks-one-card)
--
-- A copy brings no abilities to an object whose text box an exchange replaced:
-- layer 3 applies over the copy (CR 612.5, 613.1c), so none of its rows gets a
-- second opportunity.
--
-- (copy/cr-607-5-the-mimeoplasm-entering-as-another-copies-again-from-new-exiles,
-- copy/cr-614-5-a-*, and entry-replacement/cr-614-5-deadpool-* for the exchange)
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
        Just oid
          | copied oid ->
              let kept = if ReplacementCandidate.source candidate == oid && Replacement.keepsItself (ReplacementCandidate.effect candidate) then spentWith candidate else id
               in kept (Set.filter (not . ownRow oid) spent)
        _ -> spent
