{-# LANGUAGE Safe #-}

-- | Whether running an effect can differ with which object is its source, or
-- with who controls it: what Parun.Engine.Replacement.interchangeable asks of
-- the effects a replacement runs (CR 616.1).
module Parun.Engine.Interchangeable.OwnSource where

import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Monoid as Monoid
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Children as Children
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.ZoneScope as ZoneScope

-- | What two runs of one effect differ in.
data Asked
  = -- | CR 113.7: the source, its controller being the same.
    Source
  | -- | CR 109.5: the controller, "you".
    Controller
  deriving (Eq, Ord, Show)

-- | True unless shown otherwise, so every shape not listed here, a new one
-- included, is asked about: the safe direction. What the source exiled or put
-- counters with is not asked here (Parun.Engine.LinkReaders).
effectReads :: (Eq ability) => Asked -> Effect.Effect card ability -> Bool
effectReads asked effect =
  let parts = Monoid.getAny (Const.getConst (Children.effectChildren (visitors asked) effect))
   in case effect of
        Effect.Mill _ -> parts
        Effect.MoveToZone _ -> parts
        -- Who controls the effect is the cause of these (CR 609.1, 122.6).
        Effect.Destroy _ -> asked == Controller || parts
        Effect.GainLife _ -> asked == Controller || parts
        Effect.LoseGame _ -> asked == Controller || parts
        Effect.LoseLife _ -> asked == Controller || parts
        Effect.PutCounters _ -> asked == Controller || parts
        _ -> True

type Answer = Const.Const Monoid.Any

answering :: (a -> Bool) -> a -> Answer b
answering question = Const.Const . Monoid.Any . question

visitors :: (Eq ability) => Asked -> Children.EffectChildren card ability Answer
visitors asked =
  Children.MkEffectChildren
    { Children.onFilter = answering filterReads,
      Children.onQuantity = answering (quantityReads asked),
      Children.onEffect = answering (effectReads asked),
      Children.onObjectRef = answering (refReads asked),
      Children.onPlayer = answering (playerReads asked),
      Children.onSlot = answering (slotReads asked),
      Children.onDuration = answering (const True),
      Children.onCondition = answering (const True),
      Children.onCard = answering (const True),
      Children.onConjured = answering (const True),
      Children.onMelded = answering (const True),
      Children.onAbility = answering (const True),
      Children.onCost = answering (const True),
      Children.onKeyword = answering (const True),
      -- A kind of counter is the same whatever puts it (CR 122.1).
      Children.onCounterKind = answering (const False),
      Children.onWhichCounters = answering (const True),
      Children.onMovedKinds = answering (const True),
      Children.onRemovalCount = answering (const True),
      Children.onModification = answering (const True),
      Children.onPlayerEffect = answering (const True),
      Children.onReplacement = answering (const True),
      Children.onPayGate = answering (const True),
      Children.onEntryRiders = answering (/= EntryRiders.defaultValue),
      Children.onPlacement = answering (/= LibraryPlacement.defaultValue),
      Children.onCopyException = const (answering (const True)),
      Children.onFaceDown = answering (const True),
      Children.onManaAddition = answering (const True),
      Children.onOnset = answering (const True),
      Children.onMoveDuration = answering (const True),
      Children.onAimedPlayers = answering (const True),
      Children.onChosenPermanents = answering (const True),
      Children.onSubtype = answering (const False),
      Children.onColor = answering (const False),
      Children.onLooksBack = const (Const.Const mempty)
    }

slotReads :: Asked -> SlotName.SlotName -> Bool
slotReads asked slot = case asked of
  Source -> slot == Binding.triggerSource
  Controller -> slot == Binding.you

filterReads :: Filter.Filter keyword -> Bool
filterReads criterion = case criterion of
  Filter.And parts -> Foldable.any filterReads parts
  Filter.Or parts -> Foldable.any filterReads parts
  Filter.Not part -> filterReads part
  _ -> True

quantityReads :: Asked -> Quantity.Quantity -> Bool
quantityReads asked quantity = case quantity of
  Quantity.Literal _ -> False
  Quantity.InSlot slot -> slotReads asked slot
  _ -> True

playerReads :: Asked -> PlayerRef.PlayerRef -> Bool
playerReads asked player = case player of
  PlayerRef.Relative relation -> asked == Controller && relation /= PlayerRelation.AnyPlayer
  PlayerRef.InSlot slot -> slotReads asked slot
  PlayerRef.HolderOfBound _ _ slot -> slotReads asked slot
  _ -> True

refReads :: Asked -> ObjectRef.ObjectRef -> Bool
refReads asked ref =
  let parts = Monoid.getAny (Const.getConst (Children.objectRefChildren (refVisitors asked) ref))
   in case ref of
        ObjectRef.InSlot _ -> parts
        ObjectRef.TopOfLibrary _ -> parts
        ObjectRef.ChosenCardInGraveyard _ -> parts
        _ -> True

refVisitors :: Asked -> Children.ObjectRefChildren Answer
refVisitors asked =
  Children.MkObjectRefChildren
    { Children.refFilter = answering filterReads,
      Children.refQuantity = answering (quantityReads asked),
      Children.refCondition = answering (const True),
      Children.refSlot = answering (slotReads asked),
      Children.refPlayer = answering (playerReads asked),
      Children.refZones = answering (zonesRead asked),
      Children.refChooser = answering (\chooser -> asked == Controller || chooser /= Chooser.TheController),
      Children.refNested = answering (refReads asked),
      Children.refLooksBack = const (Const.Const mempty)
    }

zonesRead :: Asked -> ZoneScope.ZoneScope -> Bool
zonesRead asked scope = case scope of
  ZoneScope.Scoped (PlayerScope.Related relation) -> asked == Controller && relation /= PlayerRelation.AnyPlayer
  ZoneScope.Scoped _ -> True
  ZoneScope.InSlot slot -> slotReads asked slot
  ZoneScope.ControllerOfBound slot blocker -> slotReads asked slot || Foldable.any (slotReads asked) blocker
  ZoneScope.BoundPlayer _ -> False
