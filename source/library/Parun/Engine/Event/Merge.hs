{-# LANGUAGE Safe #-}

-- Merging permanents (CR 731) and what may meld (CR 701.42b).
module Parun.Engine.Event.Merge where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Event.Carry as Carry
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.MutateSide as MutateSide
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Zone as Zone

-- CR 701.42b: the owner, the zone and each card's id with its printing, where the
-- objects can meld. A permanent admitted here would be deleted with no zone
-- change and so no leaves-the-battlefield trigger.
--
-- The PAIR is read off each card's printing: the ability finds its counterpart
-- by name, which a copy effect fools until the exile ends it (CR 400.7), so a
-- card of another pair can reach here.
-- (data/scenarios/meld's "CR 701.42b/701.42c a meld card of another pair melds nothing")
--
-- One object is not a meld. CR 701.42b's limit to two cards needs no check,
-- since every melding ability names itself and one permanent.
meldable :: [ObjectId.ObjectId] -> GameState.GameState -> Maybe (PlayerId.PlayerId, Zone.Zone, NonEmpty.NonEmpty (ObjectId.ObjectId, PrintingId.PrintingId))
meldable victims gs = do
  (first, rest) <- case victims of
    a : b : cs -> Just (a, b : cs)
    _ -> Nothing
  firstObj <- Game.lookupObject first gs
  let owner = Object.owner firstObj
      -- One origin: CR 713.1a's ability exiles both halves before melding them.
      origin = Object.zone firstObj
      printingOf oid = do
        obj <- Game.lookupObject oid gs
        case Object.source obj of
          Source.OfCard pid | Object.owner obj == owner && Object.zone obj /= Zone.Battlefield -> do
            card <- Game.cardOfPrinting pid gs
            case Card.Type.layout card of
              Layout.Meld counterpart -> Just ((oid, pid), (Face.name (NonEmpty.head (Card.Type.faces card)), counterpart))
              _ -> Nothing
          _ -> Nothing
  cards <- traverse printingOf (first :| rest)
  let names = fmap (fst . snd) cards
  Monad.guard (Foldable.all ((\x -> Foldable.elem x names) . snd . snd) cards)
  Just (owner, origin, fmap fst cards)

-- CR 731.2 / 702.140c: merge this spell with this permanent, answering whether
-- it happened; a spell with no card behind it, or a target that is gone, leaves
-- the board untouched.
--
-- CR 731.2b: nothing enters, so no object is minted and runEntry is not called.
-- The permanent keeps its Object row, and with it everything on it (CR 731.2c).
--
-- The SPELL ceases to be an object rather than changing zones. forgetObject
-- files its CR 608.2h record for later clauses of the same resolution.
--
-- The CHARACTERISTICS are stamped into the Binding.copyOf a copy effect writes,
-- CR 613.2a putting both in one sublayer: each side as layer 1a had left it,
-- read BEFORE anything is rewritten, folded by Projection.withMergedAbilities.
--
-- The EVENT is recorded last, so CR 702.140d's trigger is gathered against a
-- permanent that already projects CR 702.140e's added abilities, or a creature
-- merged UNDER could not trigger.
--
-- CR 731.2e: the topmost side's facing is a bare field write: no CR 613.7f
-- timestamp and no GameEvent.TurnedFaceUp, since nothing turned over. Each
-- component keeps its own status until CR 731.2f's Game.withFacing.
--
-- Each side is read at LAYER 1a, before layer 1b's face-down substitution, so a
-- face-down pile turned face up is its topmost card. The exception is a
-- face-down target the spell goes OVER: it stays a face-down component (CR
-- 731.2e), and CR 708.2 leaves it only its face-down characteristics, so that is
-- what it gives the pile until CR 731.2f turns it up (Binding.setMergeCopy).
--
-- CR 731.2h's flip components are stamped as a SECOND reading of the same merge,
-- nested as PC.flipped, which Projection.stampedSnapshotOf spends once the
-- merged permanent is flipped. Stamped here because flipping is no CR 613 layer
-- to fold in later (CR 110.5a).
--
-- CR 731.2i's double-faced components are stamped as a TURNED reading beside it,
-- its own flipped reading nested the same way, which Game.turnFaceOver swaps in
-- when the merged permanent transforms (a flip component stays flipped, CR
-- 710.4). Object.face is left to an unmerged permanent: Game.shownFace reads the
-- pile's.
--
-- CR 123.5b / 613.7k / 731.2b: the spell's stickers take new timestamps at the
-- merge, in their order, after the host's, which keep theirs (CR 731.2c).
--
-- CR 702.140f: what named the spell names the permanent (referTo).
-- (data/scenarios/mutate/cr-702-140f-haste-generator-servant-s-mana-gave-a-mutating-spell-lets-the-merged.json)
--
-- `graft` folds the covered side's values, its first argument, into the topmost
-- side's: Projection.withMergedAbilities for mutate, Projection.withAugment for
-- augment, whose `sid` is a card and no spell. `act` is the event recorded,
-- if any, and who did it: the controller of the spell or effect.
merge :: (PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics) -> Maybe (PermanentAction.PermanentAction, PlayerId.PlayerId) -> ObjectId.ObjectId -> ObjectId.ObjectId -> MutateSide.MutateSide -> Game.Type.Game Bool
merge graft act sid target side = do
  gs <- State.get
  case (Game.lookupObject sid gs, Game.lookupObject target gs) of
    (Just spell, Just permanent) -> case (mergingComponent (Object.owner permanent) spell, mergeComponents permanent) of
      (Just merging, Just existing) -> do
        let -- CR 712.10's face, the one the spell would have entered showing.
            component = ShownComponent.MkShownComponent merging (Game.cardOf sid gs >>= \card -> Card.enteringFace card (Object.face spell)) (Object.facing spell)
            merged = case side of
              MutateSide.Over -> component :| existing
              MutateSide.Under -> case existing of
                first : rest -> first :| (rest <> [component])
                [] -> component :| []
            -- CR 731.2e: the topmost component's status becomes the permanent's.
            facing = case side of
              MutateSide.Over -> Object.facing spell
              MutateSide.Under -> Object.facing permanent
            -- CR 731.2a's base is the TOPMOST side, CR 702.140e's union the other.
            fold ofSpell ofHost = case side of
              MutateSide.Over -> graft ofHost ofSpell
              MutateSide.Under -> graft ofSpell ofHost
            -- What layer 1a had left each side, read off the PRE-merge board
            -- with no stored copy row covering the permanent.
            unrowed = Game.supersedeStoredCopies (Set.singleton target) gs
            reading (askSpell, askHost) board = fold (askSpell sid board) (askHost target board)
            both ask = (ask, ask)
            -- CR 731.2i: a side asked with its double-faced card turned over.
            turnedAsk ask oid = ask oid . Game.withFaceTurned oid
            -- CR 712.12a: a face-down target the spell goes OVER stays face
            -- down (CR 731.2e), so it does not turn with the pile and its
            -- turned reading is its own. (Parun.MutateSpec's "CR 712.12a a
            -- face-down component stays unturned when the pile transforms")
            hostStaysDown = side == MutateSide.Over && Facing.isFaceDown (Object.facing permanent)
            turning ask = (turnedAsk ask, if hostStaysDown then ask else turnedAsk ask)
            -- CR 731.2h's reading of the same two sides, nested as PC.flipped,
            -- and CR 731.2i's beside it, nested the same way.
            readingsWith host board =
              let hosted (askSpell, askHost) = (askSpell, host askHost)
               in ( readingOf (hosted (both Projection.copiableCharacteristicsFaceUp)) (hosted (both Projection.copiableCharacteristicsFlipped)) board,
                    readingOf (hosted (turning Projection.copiableCharacteristicsFaceUp)) (hosted (turning Projection.copiableCharacteristicsFlipped)) board
                  )
            -- CR 708.2 / 731.2e: the reading in force. A face-down target the
            -- spell goes OVER is read through layer 1b, and so gives only the
            -- abilities the rule that turned it face down lists.
            -- docs/decisions/what-a-face-down-component-gives-its-face-up-merged-permanent.md
            -- (data/scenarios/mutate's "CR 708.2 a face-down component gives
            -- its face-up pile none of its card's abilities")
            readings = readingsWith (\ask -> if hostStaysDown then Projection.copiableCharacteristics else ask)
            -- CR 731.2f: the reading once every component is face up, the
            -- target's own turned up with it.
            upReadings = readingsWith (\ask oid board -> ask oid (Game.unstashStoredCopies oid board) {GameState.objects = Map.adjust (\o -> o {Object.bindings = Binding.unstashMergeCopy (Object.bindings o)}) oid (GameState.objects board)})
            readingOf up flippedAsk board = withFlip (reading up board) (reading flippedAsk board)
            -- A reading with its flipped one nested, where the two differ. Any
            -- nesting a side's own reading carried is dropped first.
            withFlip up down =
              let plain pc = pc {PC.flipped = Nothing}
               in if plain down == plain up then plain up else (plain up) {PC.flipped = Just (plain down)}
            (resulting, resultingTurned) = readings unrowed
            resultingUp = fst (upReadings unrowed)
            -- CR 701.20a: the reading a reveal of the face-down pile shows,
            -- each side under no copy effect, which changes the permanent and
            -- never its cards. (data/scenarios/visibility's "Hauntwoods
            -- Shrieker reveals a pile mutated under a Clone as the Clone")
            uncopied o = o {Object.bindings = Binding.withoutCopyEffect (Object.bindings o)}
            shown = fst (upReadings unrowed {GameState.objects = Map.adjust uncopied target (GameState.objects unrowed)})
            -- CR 613.7 / 611.2a: a stored copy row covering the permanent is
            -- earlier than the merge, so while it lasts the merge applies OVER
            -- it, and once it ends over the stamp above. Each row keeps its own
            -- expiry and timestamp and carries the merge read over it. (the
            -- mutate scenario "CR 731.2a/613.7 a merge outranks Mirrorweave's
            -- copy at once and is recomputed when it ends")
            --
            -- The row carries CR 731.2h's flipped reading too
            -- (data/scenarios/mutate/cr-731-2h-a-merge-over-mirrorweave-s-copy-of-a-flip-card-flips-with-the-abilitie.json)
            -- and CR 731.2i's turned one (Parun.MutateSpec's "CR
            -- 731.2i/613.7 a merged permanent transforms while Mirrorweave's
            -- copy stands").
            --
            -- A row following its source's host is carved as that one
            -- attachment, its timestamp the source's (CR 613.7e), so it ends as
            -- the source leaves or becomes attached again (CR 611.3a).
            -- (data/scenarios/mutate's "Metamorphic Alteration moved off a
            -- merged permanent takes its copy along")
            alone row =
              row
                { ActiveCopy.covers = case ActiveCopy.covers row of
                    CopyCoverage.These _ -> CopyCoverage.These (Set.singleton target)
                    CopyCoverage.SourceHost _ -> CopyCoverage.Attachment target
                    CopyCoverage.Attachment _ -> CopyCoverage.Attachment target,
                  ActiveCopy.timestamp = Game.copyRowTimestamp gs row
                }
            -- CR 731.2f's reading rides as ActiveCopy.up where it differs, as
            -- Binding.setMergeCopy keeps it. (data/scenarios/mutate's "CR
            -- 731.2f a pile under Mirrorweave's copy gains its face-down
            -- component's abilities on its turn")
            rewoven row =
              let rowed = unrowed {GameState.stored = (GameState.stored unrowed) {StoredEffects.copyEffects = alone row : StoredEffects.copyEffects (GameState.stored unrowed)}}
                  (snapshot, turned) = readings rowed
                  up = fst (upReadings rowed)
               in (alone row)
                    { ActiveCopy.snapshot = snapshot,
                      ActiveCopy.turned = if turned == snapshot then Nothing else Just turned,
                      ActiveCopy.up = if up == snapshot then Nothing else Just up
                    }
            rows = fmap rewoven (filter (Game.copyCovers gs target) (StoredEffects.copyEffects (GameState.stored gs)))
        State.modify' (Carry.referTo sid target)
        -- CR 601.2i: the spell became no permanent (Carry.forgetCastBoard).
        State.modify' (Carry.forgetCastBoard fst sid)
        State.modify' (\x -> Leave.forgetObject x sid)
        joining <- State.state (Game.restampPlacements (Seq.sortOn StickerPlacement.timestamp (Object.stickers spell)))
        State.modify'
          ( \g ->
              let u = Game.supersedeStoredCopies (Set.singleton target) g
               in u
                    { GameState.stored = (GameState.stored u) {StoredEffects.copyEffects = rows <> StoredEffects.copyEffects (GameState.stored u)},
                      GameState.objects =
                        Map.adjust
                          ( \o ->
                              o
                                { Object.source = Source.OfMerge merged,
                                  Object.face = Nothing,
                                  Object.facing = facing,
                                  Object.bindings = Binding.setMergeCopy resulting resultingTurned (if resultingUp == resulting then Nothing else Just resultingUp) shown (Object.bindings o),
                                  Object.stickers = Object.stickers o <> joining
                                }
                          )
                          target
                          (GameState.objects u)
                    }
          )
        Foldable.for_ act (\(action, actor) -> State.modify' (Record.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed action target Nothing Nothing [actor] Nothing))))
        -- Commander enchantment on a commander spell that merged.
        Carry.keepEnchanted sid (Seq.singleton target)
        pure True
      _ -> pure False
    _ -> pure False

-- CR 731.2's other components, in top-to-bottom order. A MELDED permanent is one
-- component and not two, so it keeps CR 713.5c's combined back face. A token is
-- itself (CR 731.2d).
mergeComponents :: Object.Object -> Maybe [ShownComponent.ShownComponent]
mergeComponents permanent =
  let -- The one component an unmerged permanent is, showing its own face with
      -- its own status.
      alone component = Just [ShownComponent.MkShownComponent component (Object.face permanent) (Object.facing permanent)]
   in case Object.source permanent of
        Source.OfCard pid -> alone (MergeComponent.OfCard (Game.componentCardOf permanent pid))
        Source.OfMerge components -> Just (NonEmpty.toList components)
        Source.OfMeld melded -> alone (MergeComponent.OfMeld melded)
        Source.OfToken pid -> alone (MergeComponent.OfToken pid (Object.identity permanent))
        Source.OfAbility _ -> Nothing
        Source.OfTrigger _ -> Nothing
        Source.OfEmblem _ -> Nothing
        Source.OfSpellCopy _ -> Nothing
        -- No copy of a card parun mints is on the battlefield to be merged INTO: CR
        -- 723.3c's stays in exile, and a cast copy of a permanent card becomes a
        -- token as it resolves (CR 608.3f) or a merged permanent's component.
        Source.OfCardCopy _ -> Nothing
        Source.OfInherentTrigger _ -> Nothing

-- CR 731.2's OTHER side: what the merging spell contributes to the component
-- list. Nothing where the object is no spell at all.
--
-- Both COPY arms are tokens (CR 111.13, 608.3f, 731.2d): a spell copied on the
-- stack (CR 707.10)
-- (data/scenarios/mutate/cr-731-2d-111-13-a-merged-permanent-whose-topmost-component-is-a-spell-copy-is-a.json)
-- and a copy that was cast (CR 707.12)
-- (data/scenarios/kaervek-s-cast-copy-of-dirge-bat-mutates-over-a-bear-and-is-a-token.json).
--
-- `owner` is the permanent's, and a card of anyone else's keeps its own
-- (ComponentCard.owner).
mergingComponent :: PlayerId.PlayerId -> Object.Object -> Maybe MergeComponent.MergeComponent
mergingComponent owner spell = case Object.source spell of
  Source.OfCard pid -> Just (MergeComponent.OfCard (Game.componentCardOf spell pid) {ComponentCard.owner = if Object.owner spell == owner then Nothing else Just (Object.owner spell)})
  Source.OfSpellCopy pid -> Just (MergeComponent.OfToken pid Nothing)
  Source.OfCardCopy pid -> Just (MergeComponent.OfToken pid Nothing)
  -- A token an EntryRewrite.MergeInto joins to it in place of entering.
  Source.OfToken pid -> Just (MergeComponent.OfToken pid (Object.identity spell))
  Source.OfMeld _ -> Nothing
  Source.OfMerge _ -> Nothing
  Source.OfAbility _ -> Nothing
  Source.OfTrigger _ -> Nothing
  Source.OfEmblem _ -> Nothing
  Source.OfInherentTrigger _ -> Nothing

-- EntryRewrite.MergeInto: `oid` becomes part of `host` in place of entering, and
-- the host is otherwise what it was. Under it, adding nothing to its values:
-- docs/decisions/what-creatures-stuck-together-are.md. No mutation, so no
-- PermanentAction; a card, not a resolving spell nor a minted object, is seen to
-- leave its zone.
stick :: ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game ()
stick oid host = do
  before <- State.gets (Game.lookupObject oid)
  merged <- merge (\_ values -> values) Nothing oid host MutateSide.Under
  Monad.when merged . Foldable.for_ before $ \left ->
    Monad.when (Foldable.notElem (Object.zone left) [Zone.Stack, Zone.Battlefield]) $
      State.modify' (Record.recordEvent (GameEvent.LeftTheGame (LeftTheGame.MkLeftTheGame oid (Object.zone left) GameExit.IntoPermanent True)))

-- `merge`'s refusal, asked BEFORE the side is chosen, so CR 702.140c's prompt is
-- raised only where the merge will happen.
mergeable :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mergeable sid target gs = case (Game.lookupObject sid gs, Game.lookupObject target gs) of
  (Just spell, Just permanent) -> case (mergingComponent (Object.owner permanent) spell, mergeComponents permanent) of
    (Just _, Just _) -> True
    _ -> False
  _ -> False
