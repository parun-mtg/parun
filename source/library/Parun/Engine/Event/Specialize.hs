{-# LANGUAGE Safe #-}

-- Alchemy's "perpetually specializes" and "unspecializes": a card becomes another.
module Parun.Engine.Event.Specialize where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Event.Mint as Mint
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.Card as Card
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.Source as Source

-- This object becomes the card of this printing, digital-only and in no CR rule.
-- Its card's own copiable values are replaced, as a conjured duplicate's are
-- (Object.duplicate), so every later incarnation keeps them (CR 400.7), and a
-- copy effect it was under ends. The printing beneath stays, which gives the
-- card its color identity (CR 903.4a). Nothing else about the object changes:
-- docs/decisions/what-a-creature-that-specializes-keeps.md.
--
-- The EVENT is recorded last, so "when this creature specializes" is gathered
-- off the card it became.
specialize :: ObjectId.ObjectId -> PrintingId.PrintingId -> Game.Type.Game ()
specialize oid form = do
  found <- State.gets (Maybe.isJust . Game.lookupObject oid)
  Monad.when found $ do
    State.modify' (become oid form)
    State.modify' (Record.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Specialize oid Nothing Nothing [] Nothing)))

-- `specialize`'s change alone: a spell that becomes another card as it is cast
-- (CastingCosts.becomesAsPaid) does not specialize.
become :: ObjectId.ObjectId -> PrintingId.PrintingId -> GameState.GameState -> GameState.GameState
become oid form gs = case Game.lookupObject oid gs of
  Nothing -> gs
  Just object ->
    let snapshot = Mint.outsideSnapshot (Object.owner object) form gs
        became = specialized form snapshot oid object gs
     in Game.supersedeStoredCopies (Set.singleton oid) gs {GameState.objects = Map.insert oid became (GameState.objects gs)}

-- This card becomes what it was before it specialized: the printing beneath, its
-- own copiable values being put aside. A card that never specialized, such as a
-- Clone that was a copy of a form, is left as it is and nothing happened:
-- docs/decisions/what-a-creature-that-specializes-keeps.md.
unspecialize :: ObjectId.ObjectId -> Game.Type.Game ()
unspecialize oid = State.modify' $ \gs ->
  let printed pid = foldMap (foldMap (Set.singleton . Face.name) . Card.faces) (Game.cardOfPrinting pid gs)
      became object = case (Object.source object, Object.duplicate object) of
        (Source.OfCard pid, Just values) | Set.disjoint (printed pid) (PC.names values) -> object {Object.duplicate = Nothing, Object.face = Nothing}
        _ -> object
   in gs {GameState.objects = Map.adjust became oid (GameState.objects gs)}

-- `specialize`'s object, `snapshot` being the printing's values.
--
-- A merged permanent's component with the ability is what becomes the card, the
-- others staying as they are, and CR 731.2a's reading is taken again.
--
-- Implementation-defined: a merged permanent none of whose cards has the
-- ability, a copy effect having given it, changes its topmost component; a
-- melded one, both its cards.
specialized :: PrintingId.PrintingId -> PC.ProjectedCharacteristics -> ObjectId.ObjectId -> Object.Object -> GameState.GameState -> Object.Object
specialized form snapshot oid object gs =
  let bare = object {Object.face = Nothing, Object.flipped = False, Object.bindings = Binding.withoutCopies (Object.bindings object)}
      became card = card {ComponentCard.duplicate = Just snapshot}
      melded meld = meld {MeldSource.components = fmap became (MeldSource.components meld)}
   in case Object.source object of
        Source.OfMerge components ->
          let change shown =
                shown
                  { ShownComponent.component = case ShownComponent.component shown of
                      MergeComponent.OfCard card -> MergeComponent.OfCard (became card)
                      MergeComponent.OfToken _ identity -> MergeComponent.OfToken form identity
                      MergeComponent.OfMeld meld -> MergeComponent.OfMeld (melded meld),
                    ShownComponent.face = Nothing
                  }
              values shown = Projection.copiableCharacteristicsFaceUp oid gs {GameState.objects = Map.insert oid (Game.representComponent (ShownComponent.component shown) bare) {Object.face = ShownComponent.face shown} (GameState.objects gs)}
              able = Foldable.any isSpecialize . Map.keys . PC.keywords . values
              changed = changeFirst able change components
              turned shown = shown {ShownComponent.face = Monad.mplus (Game.componentTurnsTo shown gs) (ShownComponent.face shown)}
              reading (top :| rest) = Foldable.foldl' (flip Projection.withMergedAbilities) top rest
              now = reading (fmap values changed)
           in bare {Object.source = Source.OfMerge changed, Object.bindings = Binding.setMergeCopy now (reading (fmap (values . turned) changed)) Nothing now (Object.bindings bare)}
        Source.OfMeld meld -> bare {Object.source = Source.OfMeld (melded meld), Object.duplicate = Just snapshot}
        _ -> bare {Object.duplicate = Just snapshot}

isSpecialize :: Keyword.Type.Keyword -> Bool
isSpecialize keyword = case keyword of
  Keyword.Type.Specialize _ -> True
  _ -> False

-- The first member the test holds of changed, or the head where it holds of none.
changeFirst :: (a -> Bool) -> (a -> a) -> NonEmpty a -> NonEmpty a
changeFirst test change (first :| rest) = case break test (first : rest) of
  (x : before, y : after) -> x :| (before <> (change y : after))
  _ -> change first :| rest
