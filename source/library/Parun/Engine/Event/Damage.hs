{-# LANGUAGE Safe #-}

-- The damage event a source deals (CR 120) and how a batch's threads are
-- ordered before the loop settles them.
module Parun.Engine.Event.Damage where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.ObjectRestriction as ObjectRestriction
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RedirectDestination as RedirectDestination
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RestrictedAction as RestrictedAction

-- One damage event, with its deal-time riders read off the projection HERE
-- rather than re-derived when they are consumed: each is a fact about the source
-- AS THE DAMAGE IS DEALT, and the source may be gone by the time the CR 704.5h
-- SBA or a later reader asks. CR 702.2e, CR 702.90d, CR 702.15c and CR 702.80b
-- say so outright for deathtouch, infect, lifelink and wither. Rule 702.164 has
-- NO such clause, so toxic's total value (CR 702.164b) is captured by analogy
-- rather than by citation -- observably the same today, since applyDamage runs
-- in the same instant, and it keeps the CR 608.2i record self-contained.
--
-- Lifelink's rider carries WHO rather than WHETHER, because CR 702.15b's answer
-- is a player. Projection.controllerWithLastKnown answers controllerOf for a
-- source that exists, which is both of that rule's clauses at once and answers in
-- any zone, which is what CR 702.15d needs.
--
-- Read through the ...WithLastKnown readers rather than the plain ones, because
-- the source may already have CEASED by the time it deals damage -- Ghitu
-- Fire-Eater sacrifices itself to pay for the ability that then deals its
-- damage. The plain readers answer False, 0 and Nothing for an id that names
-- nothing, which would silently report every rider absent rather than as it last
-- was, against CR 702.2e, CR 702.15c, CR 702.90d, CR 702.80b and CR 608.2h.
--
-- One fallback for all of the riders, not one each: they are read here at a
-- single site off readers that share one liveness test (Game.lastKnownOf),
-- so deathtouch and lifelink cannot come to disagree about whether the source is
-- still there. Every damage the engine deals is built here, so no assignment
-- site can capture two riders and forget the third.
--
-- CR 702.76a's and CR 702.173a's three reads join them for that reason and not
-- only for uniformity: both rules ask what the source WAS "at the time it dealt
-- that damage", so a creature that connected and then died has to keep
-- answering. Commander.isCommander is the one read with no last-known fallback
-- of its own -- CR 903.3's designation sits on the OWNER (Parun.Types.Player), so
-- it survives the object, but Game.componentsOf needs the object to find the
-- card, which is why the answer is frozen here.
--
-- `cause` is CR 609.1's spell or ability whose effect deals the damage, the
-- object resolving; Nothing for damage no effect deals (CR 510's combat
-- damage) or one a replacement adds.
damageEvent :: GameState.GameState -> DamageKind.DamageKind -> Maybe ObjectId.ObjectId -> ObjectId.ObjectId -> Recipient.Recipient -> Natural.Type.Natural -> DamageEvent.DamageEvent
damageEvent gs kind cause source target amount =
  let -- One projection for the keyword and creature-type riders.
      characteristics = Projection.projectWithLastKnown Map.empty source gs
      -- CR 608.2h once for the two riders that ask it: rule 702.15b's payee and
      -- rule 702.76a's and rule 702.173a's "under your control".
      controller = Projection.controllerWithLastKnown source gs
   in withRiders
        (PC.keywords characteristics)
        DamageEvent.MkDamageEvent
          { DamageEvent.source = source,
            DamageEvent.target = target,
            DamageEvent.amount = amount,
            -- CR 120.10's excess is the batch's, settled once it is dealt.
            DamageEvent.excess = 0,
            DamageEvent.dealtByDeathtouch = False,
            DamageEvent.dealtByInfect = False,
            DamageEvent.dealtByWither = False,
            DamageEvent.dealtByToxic = 0,
            DamageEvent.dealtByLifelink = Nothing,
            DamageEvent.dealtByController = controller,
            DamageEvent.dealtByCreatureTypes = Set.filter Subtype.Engine.isCreatureType (PC.subtypes characteristics),
            DamageEvent.dealtByCommander = Commander.isCommander source gs,
            DamageEvent.dealtByCardTypes = PC.cardTypes characteristics,
            DamageEvent.dealtBySupertypes = PC.supertypes characteristics,
            DamageEvent.dealtByColors = PC.colors characteristics,
            DamageEvent.dealtByNames = PC.names characteristics,
            DamageEvent.dealtFromZone = maybe (Game.zoneOf source gs) (Just . LastKnown.zone) (Game.lastKnownOf source gs),
            -- CR 608.2h: a spell countered before it deals the damage aims as it
            -- last did.
            DamageEvent.dealtByTargets = maybe (Projection.targetSlotsOfStackObject gs source) LastKnown.targets (Game.lastKnownOf source gs),
            DamageEvent.causeTargets = foldMap (Projection.targetSlotsOfStackObject gs) cause,
            -- The batch's to stamp, with the excess.
            DamageEvent.recipientCardTypes = Set.empty,
            DamageEvent.recipientController = Nothing,
            DamageEvent.recipientToughness = Nothing,
            DamageEvent.kind = kind,
            -- The DealDamage arm's to set, from its own instruction.
            DamageEvent.unpreventable = False
          }

-- damageEvent's keyword riders, added to those the event already carries: the
-- source's own keywords as it is built, and CR 120.3's "as though its source had"
-- keywords as it is dealt (asThough). Lifelink's payee is the event's
-- dealtByController, the CR 608.2h read damageEvent made.
--
-- CR 702.164b: toxic is parameterized, so its rider is the SUM of every
-- instance's N rather than a membership test -- Projection.totalToxic's fold.
withRiders :: Map.Map Keyword.Type.Keyword Natural.Type.Natural -> DamageEvent.DamageEvent -> DamageEvent.DamageEvent
withRiders keywords de =
  let has keyword = Map.member keyword keywords
   in de
        { DamageEvent.dealtByDeathtouch = DamageEvent.dealtByDeathtouch de || has Keyword.Type.Deathtouch,
          DamageEvent.dealtByInfect = DamageEvent.dealtByInfect de || has Keyword.Type.Infect,
          DamageEvent.dealtByWither = DamageEvent.dealtByWither de || has Keyword.Type.Wither,
          DamageEvent.dealtByToxic = DamageEvent.dealtByToxic de + Keyword.totalValue KeywordFamily.Toxic keywords,
          DamageEvent.dealtByLifelink =
            if Maybe.isNothing (DamageEvent.dealtByLifelink de) && has Keyword.Type.Lifelink
              then DamageEvent.dealtByController de
              else DamageEvent.dealtByLifelink de
        }

-- The damage an event describes, if it is any.
damageOf :: GameEvent.GameEvent -> Maybe DamageEvent.DamageEvent
damageOf event = case event of
  GameEvent.DamageDealt ev -> Just ev
  GameEvent.DamagePrevented {} -> Nothing
  GameEvent.Regenerated {} -> Nothing
  GameEvent.Moved {} -> Nothing
  GameEvent.StepBegan {} -> Nothing
  GameEvent.SpellCast {} -> Nothing
  GameEvent.SpellCopied _ -> Nothing
  GameEvent.AbilityPutOntoStack _ -> Nothing
  GameEvent.BecameMonarch _ -> Nothing
  GameEvent.TookInitiative _ -> Nothing
  GameEvent.MulliganDeclared _ -> Nothing
  GameEvent.PickedToChooseStarter _ -> Nothing
  GameEvent.StartingPlayerDetermined _ -> Nothing
  GameEvent.Discarded {} -> Nothing
  GameEvent.Drew {} -> Nothing
  GameEvent.Revealed {} -> Nothing
  GameEvent.KeptDrawUnrevealed {} -> Nothing
  GameEvent.Looked {} -> Nothing
  GameEvent.Voted {} -> Nothing
  GameEvent.VoteFinished {} -> Nothing
  GameEvent.ChoseSecretly {} -> Nothing
  GameEvent.Announced {} -> Nothing
  GameEvent.ChoiceRevealed {} -> Nothing
  GameEvent.AttackerDeclared {} -> Nothing
  GameEvent.BecameBlocking {} -> Nothing
  GameEvent.BlocksDeclared {} -> Nothing
  GameEvent.AttackerBlocked {} -> Nothing
  GameEvent.AttackerUnblocked _ -> Nothing
  GameEvent.SpellCountered _ -> Nothing
  GameEvent.AbilityCountered _ -> Nothing
  GameEvent.HalfUnlocked {} -> Nothing
  GameEvent.TurnedFaceUp _ -> Nothing
  GameEvent.PermanentActed _ -> Nothing
  GameEvent.Transformed {} -> Nothing
  GameEvent.BecameDesignated {} -> Nothing
  GameEvent.Mentored {} -> Nothing
  GameEvent.Exploited {} -> Nothing
  GameEvent.BecameCrewed _ -> Nothing
  GameEvent.Convoked _ -> Nothing
  GameEvent.Saddled _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.Crewed _ -> Nothing
  GameEvent.PermanentSacrificed {} -> Nothing
  GameEvent.AbilityTriggered {} -> Nothing
  GameEvent.AbilityActivated _ -> Nothing
  GameEvent.LifeLost {} -> Nothing
  GameEvent.LifeGained {} -> Nothing
  GameEvent.CountersPut {} -> Nothing
  GameEvent.PlayerCountersPut {} -> Nothing
  GameEvent.PlayerCountersRemoved {} -> Nothing
  GameEvent.CountersRemoved {} -> Nothing
  GameEvent.ControlChanged {} -> Nothing
  GameEvent.VentureMarkerEntered {} -> Nothing
  GameEvent.BecameTarget {} -> Nothing
  GameEvent.BecameAttached {} -> Nothing
  GameEvent.BecameUnattached {} -> Nothing
  GameEvent.LeftTheGame _ -> Nothing
  GameEvent.ArrivedUnseen _ -> Nothing
  GameEvent.Milled {} -> Nothing
  GameEvent.PlayerActed _ -> Nothing
  GameEvent.CountedAct _ -> Nothing
  GameEvent.LandPlayed {} -> Nothing
  GameEvent.LostTheGame _ -> Nothing
  GameEvent.ManifestedDread {} -> Nothing
  GameEvent.FacedDilemma {} -> Nothing
  GameEvent.CommittedCrime {} -> Nothing
  GameEvent.Expended {} -> Nothing
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
  GameEvent.BecameTapped _ -> Nothing
  GameEvent.TappedToPay _ -> Nothing
  GameEvent.BecameUntapped _ -> Nothing
  GameEvent.TappedForMana _ -> Nothing
  GameEvent.ManaAdded _ -> Nothing
  GameEvent.ManaAbilityResolved _ -> Nothing
  GameEvent.CoinFlipped {} -> Nothing
  GameEvent.StickerPut _ -> Nothing
  GameEvent.ActivatedAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityFinished _ -> Nothing
  GameEvent.CardArrived _ -> Nothing

-- CR 704.5h: the damage the state-based-action check has not yet consumed.
unscannedDamage :: GameState.GameState -> [DamageEvent.DamageEvent]
unscannedDamage gs =
  Maybe.mapMaybe damageOf (Record.unscannedSbaEvents gs)

-- CR 614.1a: the noncombat damage a DamageRewrite.AlsoToSourceController row adds
-- beside the event it replaces, from the row's source, sized as the event is now,
-- to the damage source's controller as the damage is dealt (CR 108.4a,
-- Replacement.sourceController). redirectDestination is CR 801.13a's range check
-- and leaves out a player no longer in the game.
alsoDealt :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> DamageEvent.DamageEvent -> Maybe DamageEvent.DamageEvent
alsoDealt gs candidate de = case ReplacementCandidate.effect candidate of
  ReplacementEffect.DamageR (DamageR.MkDamageR _ DamageRewrite.AlsoToSourceController _ _ _) -> do
    target <- Replacement.redirectDestination gs candidate de (RedirectDestination.ControllerOf DamageDirection.DealtBy)
    pure (damageEvent gs DamageKind.Noncombat Nothing (ReplacementCandidate.source candidate) target (DamageEvent.amount de))
  _ -> Nothing

-- The damage event a rewrite moved onto a different recipient, read off the
-- event before and after as `exiledByAfter` reads a destination; Nothing for
-- any other outcome.
movedDamage :: ProposedEvent.ProposedEvent -> ProposedEvent.ProposedEvent -> Maybe DamageEvent.DamageEvent
movedDamage before after = case (before, after) of
  (ProposedEvent.WouldDealDamage old, ProposedEvent.WouldDealDamage new)
    | not (Recipient.sameReferent (DamageEvent.target new) (DamageEvent.target old)) -> Just new
  _ -> Nothing

-- CR 120.8: a damage event an amount rewrite left at 0 is no event at all, so
-- nothing later in the CR 616.1 loop has one to replace and nothing downstream
-- deals, marks or triggers on it. The arms of `apply` that can answer 0
-- without preventing anything go through here -- Scale, and
-- RedirectNext's share where CR 615.7's allocation gave the event none; the
-- prevention arms already answer Nothing at 0 (CR 615.6). Proved for Scale by
-- data/scenarios/damage-replacement's Benevolent Unicorn case; the other two
-- are regression fences.
dealing :: DamageEvent.DamageEvent -> Maybe ProposedEvent.ProposedEvent
dealing de = if DamageEvent.amount de == 0 then Nothing else Just (ProposedEvent.WouldDealDamage de)

-- CR 614.9 / 801.13a: this damage moved to a live destination, or dealt to no
-- one when the destination is outside the damage source's controller's range
-- (Replacement.sourceReaches).
redirected :: GameState.GameState -> DamageEvent.DamageEvent -> Recipient.Recipient -> Maybe ProposedEvent.ProposedEvent
redirected gs de live
  | Replacement.sourceReaches gs de live = dealing de {DamageEvent.target = live}
  | otherwise = Nothing

-- CR 120.3 / 613.11: the keywords an effect has this damage dealt as though its
-- source had (Phyrexian Unlife), asked on the board the damage is dealt on, after
-- replacement (CR 120.4b) and before any of the batch is applied, so the pattern
-- reads the final recipient and its "as long as" reads life before the damage.
-- Proved by the scenarios cr-120-3-phyrexian-unlife-turns-damage-to-you-at-0-or-less-life-into-poison
-- and cr-120-3-everlasting-torment-deals-damage-to-a-creature-as-minus-one-counters.
asThough :: GameState.GameState -> DamageEvent.DamageEvent -> DamageEvent.DamageEvent
asThough gs de = withRiders (Map.fromListWith (+) (fmap (\keyword -> (keyword, 1)) (Replacement.dealtAsThough gs de))) de

-- CR 120.4b: damage is dealt once replacement and prevention effects have
-- finished, so the riders of a source the batch turned face up (CR 708.8) are
-- read again then (damageEvent): settling one of its events turns it up for all
-- of them, with no row left to meet the rest. Every other event keeps the riders
-- it was built with, and every amount stays as modified (CR 614.6). Proved by the
-- scenarios
-- reverse-polarity-counts-every-event-of-a-source-turned-face-up-dealing-them and
-- cr-702-2b-a-masked-vampire-nighthawk-dealt-damage-first-fights-with-deathtouch-and-lifelink.
asDealt :: GameState.GameState -> GameState.GameState -> DamageEvent.DamageEvent -> DamageEvent.DamageEvent
asDealt before after de =
  let faceDown gs = maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject (DamageEvent.source de) gs)
   in if faceDown before && not (faceDown after)
        -- The cause's targets are no rider of the source, and are kept.
        then (damageEvent after (DamageEvent.kind de) Nothing (DamageEvent.source de) (DamageEvent.target de) (DamageEvent.amount de)) {DamageEvent.causeTargets = DamageEvent.causeTargets de}
        else de

-- Which threads settle this round. A row that adds damage or moves it (CR
-- 614.9), is its event's only effect and that nobody may decline asks no one
-- anything (CR 616.1's "two or more"), so it goes ahead of every question.
-- Otherwise the adding thread's first question or choice -- its chooser's CR
-- 616.1 choice, else the row's "may" (Blood of the Martyr) -- takes its APNAP
-- turn (CR 101.4): the earliest such seat's adding threads settle, behind
-- every thread whose first question or choice is an earlier seat's
-- (`threadShapes`). A thread with neither waits, its shield free to meet what
-- is added.
-- docs/decisions/whether-damage-a-replacement-adds-joins-a-division-already-owed.md.
-- Seats rank by `order` (settleThreads). Proved for a "may" by the scenarios
-- blood-of-the-martyr-lone-waits-for-an-earlier-seat-s-battletide-alchemist
-- and blood-of-the-martyr-lone-waits-for-an-earlier-seat-s-order-choice.
settlesFirst :: [PlayerId.PlayerId] -> Replacement.Tally -> GameState.GameState -> [Replacement.DamageThread] -> Replacement.DamageThread -> Bool
settlesFirst order tally gs threads =
  let (adds, lone, _, _, turn) = threadShapes order tally gs threads
      -- settlingSeat's, off this walk's `turn`; see #11568.
      seat thread = Maybe.fromMaybe (Replacement.apnapRank order gs (fst thread)) (turn thread)
      adding = filter adds threads
      earliest = Foldable.minimum (fmap seat adding)
   in if Foldable.any lone threads
        then lone
        else
          if Foldable.null adding
            then const True
            else \thread -> (seat thread == earliest && adds thread) || maybe False (< earliest) (turn thread)

-- Where a thread settling this round takes its turn (CR 101.4): the seat of its
-- first question or CR 616.1 choice, else its chooser's. Seats rank by `order`
-- (settleThreads). Proved by the scenarios
-- battletide-alchemist-on-another-player-s-damage-asks-in-its-controller-s-seat
-- and team/cr-805-6-damage-a-teammate-s-alchemist-on-an-opponent-s-damage-raises-the-order.
settlingSeat :: [PlayerId.PlayerId] -> Replacement.Tally -> GameState.GameState -> [Replacement.DamageThread] -> Replacement.DamageThread -> Int
settlingSeat order tally gs threads =
  let (_, _, _, _, turn) = threadShapes order tally gs threads
   in \thread -> Maybe.fromMaybe (Replacement.apnapRank order gs (fst thread)) (turn thread)

-- What settlesFirst reads of each thread: whether a row of it adds or moves
-- damage; whether that row is its only one and nobody may decline it; whether
-- its chooser has a question or a CR 616.1 choice there; who has a question
-- there, CR 616.1's order choice aside, being its chooser for a CR 615.7
-- division and the controller of each row it may decline (Battletide
-- Alchemist's "may", CR 615.1a), whoever chooses there; and the seat of its
-- first question or choice. The chooser's comes
-- first when it has one, since its order choice precedes every row's "may";
-- otherwise the earliest seat with a "may" there; Nothing with no question.
threadShapes :: [PlayerId.PlayerId] -> Replacement.Tally -> GameState.GameState -> [Replacement.DamageThread] -> (Replacement.DamageThread -> Bool, Replacement.DamageThread -> Bool, Replacement.DamageThread -> Bool, Replacement.DamageThread -> [PlayerId.PlayerId], Replacement.DamageThread -> Maybe Int)
threadShapes order tally gs threads =
  let delivers de row = Maybe.isJust (alsoDealt gs row de) || Foldable.any Replacement.redirects (Replacement.damageRewriteOf row)
      -- One walk of the board's rows for every thread asked; see #11568.
      affecting = Projection.replacementsAffecting gs
      rowsOf = threadRows affecting tally gs
      adds thread = Foldable.any (delivers (fst thread)) (rowsOf thread)
      lone thread =
        adds thread && case rowsOf thread of
          [row] -> Maybe.isNothing (decliner row)
          _ -> False
      asked = Replacement.questioned order tally gs threads
      chooserOf = Replacement.chooserOf gs . ProposedEvent.WouldDealDamage . fst
      ownQuestion thread = if Foldable.elem thread asked then Maybe.maybeToList (chooserOf thread) else []
      askers thread = Set.toList (Set.fromList (ownQuestion thread <> Maybe.mapMaybe decliner (rowsOf thread)))
      chooses thread = Foldable.length (rowsOf thread) >= 2 || Foldable.any (\pid -> Foldable.elem pid (askers thread)) (chooserOf thread)
      turn thread
        | chooses thread = Just (Replacement.apnapRank order gs (fst thread))
        | otherwise = case askers thread of
            [] -> Nothing
            pids -> Just (Foldable.minimum (fmap (Replacement.seatOf order) pids))
   in (adds, lone, chooses, askers, turn)

-- CR 615.1a / 614.9: who may decline this row (Battletide Alchemist's or Blood
-- of the Martyr's "may"), its controller; Nothing for a row nobody may decline.
decliner :: ReplacementCandidate.ReplacementCandidate -> Maybe PlayerId.PlayerId
decliner row = case ReplacementCandidate.effect row of
  ReplacementEffect.DamageR r | DamageR.optional r -> ReplacementCandidate.controller row
  _ -> Nothing

-- The rows reaching this damage that their controller may decline, whose
-- answer is that player's for this recipient alone (Replacement.oneThreadPerRecipient):
-- every one on joined parts, and on a lone part only those already answered
-- for this source and recipient in the batch (Replacement.earlierAnswer),
-- whose answer covers it. Proved by the scenarios
-- battletide-alchemist-declined-for-another-player-gives-no-answer-to-a-part-moved-onto-hers
-- and battletide-alchemist-not-asked-again-for-a-part-moved-onto-an-unhit-player.
declinable :: Replacement.Tally -> GameState.GameState -> Bool -> DamageEvent.DamageEvent -> Set.Set CandidateId.CandidateId
declinable tally gs joined de =
  let event = ProposedEvent.WouldDealDamage de
      answered row = joined || Maybe.isJust (Replacement.earlierAnswer tally row event)
   in Set.fromList (fmap ReplacementCandidate.identity (filter (\row -> Maybe.isJust (decliner row) && answered row) (Replacement.applicable (Projection.replacementsAffecting gs) Nothing gs event)))

-- The rows still applicable to a thread: those CR 614.5 has not spent on it
-- and no earlier answer in the batch declined (Replacement.declinedEarlier) or
-- passed over (Replacement.withoutPassedOver, kept to agree with what
-- Step.freshCandidates offers; no scenario tells it apart here),
-- `affecting` being Projection.replacementsAffecting of `gs`.
threadRows :: [Projection.AffectingRow] -> Replacement.Tally -> GameState.GameState -> Replacement.DamageThread -> [ReplacementCandidate.ReplacementCandidate]
threadRows affecting tally gs (de, spent) =
  let event = ProposedEvent.WouldDealDamage de
   in Replacement.withoutPassedOver gs tally event (filter (\row -> not (Set.member (ReplacementCandidate.identity row) spent || Replacement.declinedEarlier tally row event)) (Replacement.applicable affecting Nothing gs event))

-- CR 805.6: whether the order these active teammates settle in changes the
-- game. Which of two teammates ranks first decides whether the second's
-- thread waits for what the first's adds or moves (settlesFirst), and that is
-- observable only where the damage lands on a recipient whose thread holds a
-- question of the second's (CR 616.1, `landsFor`) or, choosing there, rows whose
-- order shows (Replacement.interchangeable): a lone row nobody may decline
-- goes ahead of every question, damage landing elsewhere meets none of the
-- second's choices, and rows that commute are no choice. The first is the
-- teammate whose turn the adding thread takes, its decliner where only a
-- "may" asks there (Blood of the Martyr): the team scenarios
-- cr-805-6-damage-blood-of-the-martyr-on-an-opponent-s-creature-raises-the-order
-- and cr-805-6-damage-blood-of-the-martyr-on-a-teammate-s-creature-raises-no-order
-- prove it. The team scenarios
-- cr-805-6-damage-eye-for-an-eye-adds-elsewhere-raises-no-order,
-- cr-805-6-damage-eye-for-an-eye-adds-onto-its-own-chooser-raises-no-order,
-- cr-805-6-damage-onto-a-teammate-s-commuting-furnaces-raises-no-order,
-- cr-805-6-damage-a-lone-eye-for-an-eye-raises-no-order and
-- cr-805-6-damage-a-teammate-with-no-choice-raises-no-order prove each.
teamOrderMatters :: Replacement.Tally -> GameState.GameState -> [Replacement.DamageThread] -> [PlayerId.PlayerId] -> Bool
teamOrderMatters tally gs threads team =
  let (_, lone, chooses, askers, _) = threadShapes (Game.apnapOrder gs) tally gs threads
      rowsOf = threadRows (Projection.replacementsAffecting gs) tally gs
      chooserOf = Replacement.chooserOf gs . ProposedEvent.WouldDealDamage . fst
      deciders thread =
        if chooses thread
          then filter (\pid -> Foldable.elem pid (askers thread) || not (Replacement.interchangeable gs (rowsOf thread))) (Maybe.maybeToList (chooserOf thread))
          else askers thread
      -- Whose turn a thread takes (threadShapes' `turn`); `landsFor` holds only
      -- for an adding one.
      adders = do
        thread <- threads
        pid <- if chooses thread then Maybe.maybeToList (chooserOf thread) else askers thread
        Monad.guard (Foldable.elem pid team)
        pure (pid, thread)
      decided = do
        thread <- threads
        Just chooser <- [chooserOf thread]
        decider <- filter (\pid -> Foldable.elem pid team) (deciders thread)
        pure (decider, chooser)
   in not (Foldable.any lone threads)
        && Foldable.or
          ( do
              (adder, added) <- adders
              (decider, chooser) <- decided
              pure (adder /= decider && Foldable.any (landsFor gs chooser (fst added)) (rowsOf added))
          )

-- Whether damage this row adds to or moves off `de` may land on a recipient
-- `pid` chooses for (CR 616.1): what it adds, read off its recipient, and
-- anything it redirects, whose destination is not read here.
landsFor :: GameState.GameState -> PlayerId.PlayerId -> DamageEvent.DamageEvent -> ReplacementCandidate.ReplacementCandidate -> Bool
landsFor gs pid de row =
  Foldable.any ((== Just pid) . Replacement.chooserOf gs . ProposedEvent.WouldDealDamage) (alsoDealt gs row de)
    || Foldable.any Replacement.redirects (Replacement.damageRewriteOf row)

-- CR 701.19c: a standing prohibition (Hurr Jackal) or a printed static one
-- (RestrictedAction.Regenerate, Bone Shaman's granted "can't be regenerated
-- this turn") forbids regeneration of the permanent it names, so the
-- destruction this funnel is about to propose is one that can't be
-- regenerated whatever its cause supplied. The rule's own reading
-- -- the shield is still created and simply "not applied" -- is what makes this
-- the right seam: Replacement.admits refuses the candidate, so CR 616.1 never
-- offers it and the shield is never spent.
--
-- One-directional. A prohibition can only turn Regenerable into
-- CantBeRegenerated; nothing in CR 701.19 permits the converse, so Terror's
-- clause survives an empty store.
--
-- Read off the board applyReplacementsIn is about to gather from -- `asOf` when
-- the caller supplied one (CR 704.3's whole pass, Event.destroyInBatch), the
-- live state otherwise -- so a CR 608.2f batch cannot see the prohibition and
-- the replacement pass disagree about which board they are on.
strengthen :: GameState.GameState -> ObjectId.ObjectId -> Regenerability.Regenerability -> Regenerability.Regenerability
strengthen gs oid regenerability =
  if Set.member oid (RestrictedCreatures.prohibited Prohibition.Regenerate [oid] gs)
    || ObjectRestriction.prohibited RestrictedAction.Regenerate oid gs
    then Regenerability.CantBeRegenerated
    else regenerability
