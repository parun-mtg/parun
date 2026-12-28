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
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Layout as Layout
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

-- CR 701.42b: the owner, the zone and each card's id with its printing, in the
-- order named, where the objects can meld: cards of one owner whose layout is
-- Meld, each one's counterpart among them, none already on the battlefield. The
-- ids are the departing incarnations, for the caller's CR 608.2h records and CR
-- 400.7 event.
--
-- A permanent admitted here would be deleted with no zone change and so no
-- leaves-the-battlefield trigger; CR 713.1a exiles both halves first, so no
-- card in the pool reaches that refusal.
--
-- The PAIR is read off each card's printing rather than off the ability: its
-- melding ability finds its counterpart by name, which a copy effect fools until
-- the exile ends it (CR 400.7), so a card of another pair can reach here.
-- data/scenarios/meld's "CR 701.42b/701.42c a meld card of another pair melds nothing"
-- is the proof.
--
-- Two or more: one object is not a meld, and a melding ability whose counterpart
-- is gone by resolution refuses here. CR 701.42b's limit to two cards needs no
-- check: every melding ability names itself and one permanent, so a third never
-- arrives.
meldable :: [ObjectId.ObjectId] -> GameState.GameState -> Maybe (PlayerId.PlayerId, Zone.Zone, NonEmpty.NonEmpty (ObjectId.ObjectId, PrintingId.PrintingId))
meldable victims gs = do
  (first, rest) <- case victims of
    a : b : cs -> Just (a, b : cs)
    _ -> Nothing
  firstObj <- Game.lookupObject first gs
  let owner = Object.owner firstObj
      -- One origin, read off the first card: CR 713.1a's ability exiles both
      -- halves before melding them, so they always share a zone.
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
-- files its CR 608.2h record, so a later clause of the same resolution can
-- still read its source.
--
-- The CHARACTERISTICS are stamped into the Binding.copyOf a copy effect writes,
-- CR 613.2a putting both in one sublayer: each side as layer 1a had left it,
-- read BEFORE anything is rewritten, folded by Projection.withMergedAbilities
-- (see #3371).
--
-- The EVENT is recorded last, after the merge has landed, so CR 702.140d's
-- "whenever this creature mutates" trigger is gathered against a permanent that
-- already projects rule 702.140e's added abilities -- which is what lets a
-- Cubwarden merged UNDER trigger at all.
--
-- CR 731.2e: the topmost side's facing is written onto the permanent as a bare
-- field write: no CR 613.7f timestamp and no GameEvent.TurnedFaceUp, since
-- nothing turned over. Each component keeps its own status
-- (Parun.Types.ShownComponent) until CR 731.2f's Game.withFacing.
--
-- Each side's record is read at LAYER 1a, before layer 1b's face-down
-- substitution (Projection.copiableCharacteristicsFaceUp), which is CR 613.2a's
-- own placement of the merge, so a face-down pile turned face up is its
-- topmost card. The exception is a face-down target the spell goes OVER: it
-- stays a face-down component (CR 731.2e), and CR 708.2 leaves it only its
-- face-down characteristics, so that is what it gives the pile until CR
-- 731.2f turns it up with the rest (Binding.setMergeCopy).
--
-- CR 731.2h's flip components are stamped as a SECOND reading of the same merge,
-- both sides read again through Projection.copiableCharacteristicsFlipped and
-- nested in the stamp as PC.flipped, and Projection.stampedSnapshotOf spends it
-- once the merged permanent is flipped -- off a rewoven stored copy row's
-- PC.flipped while one covers the permanent. Two readings rather than one because CR 110.5a keeps status out of the
-- characteristics: flipping is no CR 613 layer to fold in later, and CR 731.2a
-- fixes this stamp's timestamp at the merge, so what the flip may reach is
-- decided here or nowhere.
--
-- CR 731.2i's double-faced components are stamped as a TURNED reading beside
-- it, both sides read again with Game.withFaceTurned's double-faced card
-- turned over and its own flipped reading nested the same way, which Game.turnFaceOver
-- swaps in when the merged permanent transforms -- for the flipped reading's
-- reason, and flipped reading and all, since a flip component stays flipped (CR
-- 710.4).
-- Each component keeps the face it showed (Parun.Types.ShownComponent), and
-- Object.face is left to an unmerged permanent: Game.shownFace reads the pile's.
--
-- CR 123.5b / 613.7k / 731.2b: the spell's stickers take new timestamps at the
-- merge, in their order, after the host's, which keep theirs (CR 731.2c).
--
-- CR 702.140f: what named the spell names the permanent (referTo).
-- data/scenarios/mutate/cr-702-140f-haste-generator-servant-s-mana-gave-a-mutating-spell-lets-the-merged.json
-- proves it.
merge :: ObjectId.ObjectId -> ObjectId.ObjectId -> MutateSide.MutateSide -> Game.Type.Game Bool
merge sid target side = do
  gs <- State.get
  case (Game.lookupObject sid gs, Game.lookupObject target gs) of
    (Just spell, Just permanent) -> case (mergingComponent spell, mergeComponents permanent) of
      (Just merging, Just existing) -> do
        let -- CR 712.10's face, the one the spell would have entered showing.
            component = ShownComponent.MkShownComponent merging (Game.cardOf sid gs >>= \card -> Card.enteringFace card (Object.face spell)) (Object.facing spell)
            merged = case side of
              MutateSide.Over -> component :| existing
              MutateSide.Under -> case existing of
                first : rest -> first :| (rest <> [component])
                [] -> component :| []
            -- CR 731.2e: the topmost component's status becomes the
            -- permanent's, so Over takes the spell's facing and Under leaves the
            -- permanent showing whichever way it already was.
            facing = case side of
              MutateSide.Over -> Object.facing spell
              MutateSide.Under -> Object.facing permanent
            -- CR 731.2a's base is the TOPMOST side and CR 702.140e's union comes
            -- from the other, which is the whole of what the side decides.
            fold ofSpell ofHost = case side of
              MutateSide.Over -> Projection.withMergedAbilities ofHost ofSpell
              MutateSide.Under -> Projection.withMergedAbilities ofSpell ofHost
            -- What layer 1a had left each side, read off the PRE-merge board
            -- with no stored copy row covering the permanent: the spell's own
            -- record and the permanent's, which is its copy stamp where an
            -- earlier copy effect gave it one and its printed seed otherwise.
            unrowed = Game.supersedeStoredCopies (Set.singleton target) gs
            reading (askSpell, askHost) board = fold (askSpell sid board) (askHost target board)
            both ask = (ask, ask)
            -- CR 731.2i: a side asked with its double-faced card turned over.
            -- A side with nothing to transform reads as it did, and a merged
            -- side swaps in the turned reading its own merge stamped.
            turnedAsk ask oid = ask oid . Game.withFaceTurned oid
            -- CR 712.12a: a face-down target the spell goes OVER stays face
            -- down under a face-up topmost component (CR 731.2e), so it does
            -- not turn with the pile and its turned reading is its own.
            -- Parun.MutateSpec's "CR 712.12a a face-down component stays
            -- unturned when the pile transforms" proves it.
            hostStaysDown = side == MutateSide.Over && Facing.isFaceDown (Object.facing permanent)
            turning ask = (turnedAsk ask, if hostStaysDown then ask else turnedAsk ask)
            -- CR 731.2h's reading of the same two sides, nested as PC.flipped:
            -- each flip component's alternative characteristics in place of its
            -- normal ones, and every other component's record unchanged. CR
            -- 731.2i's reading beside it, each double-faced component turned
            -- over, with its own flipped reading nested the same way.
            readingsWith host board =
              let hosted (askSpell, askHost) = (askSpell, host askHost)
               in ( readingOf (hosted (both Projection.copiableCharacteristicsFaceUp)) (hosted (both Projection.copiableCharacteristicsFlipped)) board,
                    readingOf (hosted (turning Projection.copiableCharacteristicsFaceUp)) (hosted (turning Projection.copiableCharacteristicsFlipped)) board
                  )
            -- CR 708.2 / 731.2e: the reading in force. A face-down target the
            -- spell goes OVER stays face down, so it gives the pile its
            -- face-down characteristics, read through layer 1b, and with them
            -- only the abilities the rule that turned it face down lists. A
            -- face-up target that is itself such a pile gives its own reading
            -- in force the same way.
            -- docs/decisions/what-a-face-down-component-gives-its-face-up-merged-permanent.md;
            -- data/scenarios/ mutate's "CR 708.2 a face-down component gives
            -- its face-up pile none of its card's abilities" proves it.
            readings = readingsWith (\ask -> if hostStaysDown then Projection.copiableCharacteristics else ask)
            -- CR 731.2f: the reading once every component is face up, which
            -- Binding.setMergeCopy keeps where it differs from the one in
            -- force: the target's own components turned up with it.
            upReadings = readingsWith (\ask oid board -> ask oid (Game.unstashStoredCopies oid board) {GameState.objects = Map.adjust (\o -> o {Object.bindings = Binding.unstashMergeCopy (Object.bindings o)}) oid (GameState.objects board)})
            readingOf up flippedAsk board = withFlip (reading up board) (reading flippedAsk board)
            -- A reading with its flipped one nested, where the two differ; any
            -- nesting a side's own reading carried is that side's, not this
            -- merge's, so it is dropped first.
            withFlip up down =
              let plain pc = pc {PC.flipped = Nothing}
               in if plain down == plain up then plain up else (plain up) {PC.flipped = Just (plain down)}
            (resulting, resultingTurned) = readings unrowed
            resultingUp = fst (upReadings unrowed)
            -- CR 701.20a: the reading a reveal of the face-down pile shows,
            -- each side under no copy effect -- the permanent's stamp left
            -- out, and a merged permanent's own shown reading in place of its
            -- merge (Binding.withoutCopyEffect). A copy effect changes the
            -- permanent and never its cards, so the reading carries none.
            -- data/scenarios/visibility's "Hauntwoods Shrieker reveals a pile
            -- mutated under a Clone as the Clone" proves it.
            uncopied o = o {Object.bindings = Binding.withoutCopyEffect (Object.bindings o)}
            shown = fst (upReadings unrowed {GameState.objects = Map.adjust uncopied target (GameState.objects unrowed)})
            -- CR 613.7 / 611.2a: a stored copy row covering the permanent is
            -- earlier than the merge, so while it lasts the merge applies OVER
            -- it, and once it ends over the stamp above. Each row keeps its own
            -- expiry and timestamp and carries the merge read over it.
            -- The mutate scenario "CR 731.2a/613.7 a merge outranks Mirrorweave's
            -- copy at once and is recomputed when it ends" proves both.
            --
            -- The row carries CR 731.2h's flipped reading of the merge as its
            -- PC.flipped, as the binding does.
            -- data/scenarios/mutate/cr-731-2h-a-merge-over-mirrorweave-s-copy-of-a-flip-card-flips-with-the-abilitie.json
            -- proves it. CR 731.2i's turned reading rides
            -- as ActiveCopy.turned, flipped reading and all: Parun.MutateSpec's
            -- "CR 731.2i/613.7 a merged permanent transforms while
            -- Mirrorweave's copy stands" proves it.
            --
            -- A row following its source's host is carved as that one
            -- attachment, its timestamp the source's (CR 613.7e), so it ends as
            -- the source leaves or becomes attached again (CR 611.3a).
            -- data/scenarios/mutate's "Metamorphic Alteration moved off a merged
            -- permanent takes its copy along" proves it.
            alone row =
              row
                { ActiveCopy.covers = case ActiveCopy.covers row of
                    CopyCoverage.These _ -> CopyCoverage.These (Set.singleton target)
                    CopyCoverage.SourceHost _ -> CopyCoverage.Attachment target
                    CopyCoverage.Attachment _ -> CopyCoverage.Attachment target,
                  ActiveCopy.timestamp = Game.copyRowTimestamp gs row
                }
            -- CR 731.2f's reading with every component face up rides as
            -- ActiveCopy.up where it differs, as Binding.setMergeCopy keeps
            -- it: data/scenarios/mutate's "CR 731.2f a pile under
            -- Mirrorweave's copy gains its face-down component's abilities on
            -- its turn" proves it.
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
        State.modify' (Record.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Mutate target Nothing Nothing [] Nothing)))
        pure True
      _ -> pure False
    _ -> pure False

-- CR 731.2's "any other components that were representing it", in top-to-bottom
-- order: one card for an ordinary card (CR 108.2, Game.componentCardOf), and the
-- existing stack for a permanent already merged.
--
-- The TOKEN arm is CR 731.2d's own subject: a token is a component like any
-- other, and what its being on top decides is only whether the merged permanent
-- is a token, which Parun.Engine.Game.sourceIsToken reads off the head.
--
-- The MELD arm is one component and not two, which is the reading CR 731.2a can
-- answer -- Parun.Types.MergeComponent's OfMeld arm derives it -- so a melded
-- permanent that is mutated under keeps CR 713.5c's combined back face and one
-- that is mutated over contributes that face's abilities (CR 702.140e).
mergeComponents :: Object.Object -> Maybe [ShownComponent.ShownComponent]
mergeComponents permanent =
  let -- The one component an unmerged permanent is, showing its own face with
      -- its own status.
      alone component = Just [ShownComponent.MkShownComponent component (Object.face permanent) (Object.facing permanent)]
   in case Object.source permanent of
        Source.OfCard pid -> alone (MergeComponent.OfCard (Game.componentCardOf permanent pid))
        Source.OfMerge components -> Just (NonEmpty.toList components)
        Source.OfMeld melded -> alone (MergeComponent.OfMeld melded)
        Source.OfToken pid -> alone (MergeComponent.OfToken pid)
        Source.OfAbility _ -> Nothing
        Source.OfTrigger _ -> Nothing
        Source.OfEmblem _ -> Nothing
        Source.OfSpellCopy _ -> Nothing
        -- No copy of a card parun mints is on the battlefield to be merged INTO: CR
        -- 723.3c's stays in exile, and a cast copy of a permanent card (Shiko,
        -- Paragon of the Way) becomes a token as it resolves (CR 608.3f,
        -- Parun.Engine.Event.Core) or a merged permanent's component
        -- (`mergingComponent` below).
        Source.OfCardCopy _ -> Nothing
        Source.OfInherentTrigger _ -> Nothing

-- CR 731.2's OTHER side: "the card or copy that represented that object", which
-- is what the merging spell contributes to the component list. Only a card or a
-- copy of one can be a spell on the stack -- a token is never one (CR 111.1) and
-- a melded permanent is put onto the battlefield (CR 701.42a).
--
-- Both COPY arms are tokens: a copy of a permanent spell becomes one as it
-- resolves (CR 111.13, 608.3f), merging included, so CR 731.2d makes the
-- merged permanent a token while the copy is topmost.
-- data/scenarios/mutate/cr-731-2d-111-13-a-merged-permanent-whose-topmost-component-is-a-spell-copy-is-a.json
-- proves it of a spell copied on the stack (CR 707.10), and
-- data/scenarios/kaervek-s-cast-copy-of-dirge-bat-mutates-over-a-bear-and-is-a-token.json
-- of a copy that was cast (CR 707.12).
--
-- Nothing where the object is no spell at all, which `merge` and `mergeable`
-- both report as a refusal.
mergingComponent :: Object.Object -> Maybe MergeComponent.MergeComponent
mergingComponent spell = case Object.source spell of
  Source.OfCard pid -> Just (MergeComponent.OfCard (Game.componentCardOf spell pid))
  Source.OfSpellCopy pid -> Just (MergeComponent.OfToken pid)
  Source.OfCardCopy pid -> Just (MergeComponent.OfToken pid)
  Source.OfMeld _ -> Nothing
  Source.OfMerge _ -> Nothing
  Source.OfToken _ -> Nothing
  Source.OfAbility _ -> Nothing
  Source.OfTrigger _ -> Nothing
  Source.OfEmblem _ -> Nothing
  Source.OfInherentTrigger _ -> Nothing

-- `merge` above's refusal, asked by Parun.Engine.Stack BEFORE the side is
-- chosen, so CR 702.140c's prompt is raised only where the merge will happen.
mergeable :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mergeable sid target gs = case (Game.lookupObject sid gs, Game.lookupObject target gs) of
  (Just spell, Just permanent) -> case (mergingComponent spell, mergeComponents permanent) of
    (Just _, Just _) -> True
    _ -> False
  _ -> False
