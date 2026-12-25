{-# LANGUAGE Safe #-}

-- Parun.CodecSpec's chunk of the types starting with D to E.
module Parun.CodecSpec.DToE where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DamageDirectionSpec
import qualified Parun.Codec.DamageEventSpec
import qualified Parun.Codec.DamageExtentSpec
import qualified Parun.Codec.DamageIsSpec
import qualified Parun.Codec.DamageKindSpec
import qualified Parun.Codec.DamagePartSpec
import qualified Parun.Codec.DamagePatternSpec
import qualified Parun.Codec.DamagePreventedSpec
import qualified Parun.Codec.DamageRSpec
import qualified Parun.Codec.DamageRecipientSpec
import qualified Parun.Codec.DamageRewriteSpec
import qualified Parun.Codec.DamageSourcesSpec
import qualified Parun.Codec.DamageTallySpec
import qualified Parun.Codec.DamageTriggerSpec
import qualified Parun.Codec.DamagedPartySpec
import qualified Parun.Codec.DaytimeSpec
import qualified Parun.Codec.DealDamageSpec
import qualified Parun.Codec.DealtDamageSpec
import qualified Parun.Codec.DealtDamageToSpec
import qualified Parun.Codec.DeciderSpec
import qualified Parun.Codec.DeckLimitSpec
import qualified Parun.Codec.DeclarationTriggerSpec
import qualified Parun.Codec.DeclaredRoleSpec
import qualified Parun.Codec.DefendersAreSpec
import qualified Parun.Codec.DefenseSpec
import qualified Parun.Codec.DeferredLotSpec
import qualified Parun.Codec.DefinedXSpec
import qualified Parun.Codec.DelayedKindSpec
import qualified Parun.Codec.DelayedTriggerSpec
import qualified Parun.Codec.DepartureSpec
import qualified Parun.Codec.DesignateSpec
import qualified Parun.Codec.DesignationSpec
import qualified Parun.Codec.DestroySpec
import qualified Parun.Codec.DestructionCauseSpec
import qualified Parun.Codec.DestructionRSpec
import qualified Parun.Codec.DestructionRewriteSpec
import qualified Parun.Codec.DevotionColorsSpec
import qualified Parun.Codec.DevotionSpec
import qualified Parun.Codec.DevourCountSpec
import qualified Parun.Codec.DevourSpec
import qualified Parun.Codec.DiceReadingSpec
import qualified Parun.Codec.DieRollRSpec
import qualified Parun.Codec.DieRollRewriteSpec
import qualified Parun.Codec.DifferentInSpec
import qualified Parun.Codec.DiscardCardsSpec
import qualified Parun.Codec.DiscardCauseSpec
import qualified Parun.Codec.DiscardMatchSpec
import qualified Parun.Codec.DiscardSpec
import qualified Parun.Codec.DiscardSubjectSpec
import qualified Parun.Codec.DiscardTriggerSpec
import qualified Parun.Codec.DiscardWaySpec
import qualified Parun.Codec.DiscardedSpec
import qualified Parun.Codec.DistinctOfSpec
import qualified Parun.Codec.DivideSpec
import qualified Parun.Codec.DivisionBoundSpec
import qualified Parun.Codec.DoesNotUntapNextSpec
import qualified Parun.Codec.DraftBoosterSpec
import qualified Parun.Codec.DraftNoteSpec
import qualified Parun.Codec.DraftNoteTallySpec
import qualified Parun.Codec.DrawCountRSpec
import qualified Parun.Codec.DrawCountRewriteSpec
import qualified Parun.Codec.DrawKindSpec
import qualified Parun.Codec.DrawRSpec
import qualified Parun.Codec.DrawRevealSpec
import qualified Parun.Codec.DrawRewriteSpec
import qualified Parun.Codec.DrawSpec
import qualified Parun.Codec.DrawnUnderSpec
import qualified Parun.Codec.DrewSpec
import qualified Parun.Codec.DungeonRoomSpec
import qualified Parun.Codec.DurationEventSpec
import qualified Parun.Codec.DurationSpec
import qualified Parun.Codec.DuringPhaseSpec
import qualified Parun.Codec.EachCardFromAmongSpec
import qualified Parun.Codec.EachCardInExiledPileSpec
import qualified Parun.Codec.EachCardInGraveyardSpec
import qualified Parun.Codec.EachCardInHiddenZoneSpec
import qualified Parun.Codec.EarlierChoicesSpec
import qualified Parun.Codec.EchoSpec
import qualified Parun.Codec.EffectSpec
import qualified Parun.Codec.EmergeSpec
import qualified Parun.Codec.EmperorsSpec
import qualified Parun.Codec.EnclosingEventSpec
import qualified Parun.Codec.EndTurnSignalSpec
import qualified Parun.Codec.EndedGameSpec
import qualified Parun.Codec.EndingStepSpec
import qualified Parun.Codec.EnlistedSpec
import qualified Parun.Codec.EnteredZoneSpec
import qualified Parun.Codec.EnteringTogetherSpec
import qualified Parun.Codec.EntersTriggerSpec
import qualified Parun.Codec.EntersWithSpec
import qualified Parun.Codec.EntrantSpec
import qualified Parun.Codec.EntriesTriggerSpec
import qualified Parun.Codec.EntryActSpec
import qualified Parun.Codec.EntryAttackSpec
import qualified Parun.Codec.EntryBearerSpec
import qualified Parun.Codec.EntryBlockSpec
import qualified Parun.Codec.EntryControllerSpec
import qualified Parun.Codec.EntryDivisionSpec
import qualified Parun.Codec.EntryExtentSpec
import qualified Parun.Codec.EntryFlipSpec
import qualified Parun.Codec.EntryHostSpec
import qualified Parun.Codec.EntryLinkSpec
import qualified Parun.Codec.EntryOptionSpec
import qualified Parun.Codec.EntryOriginSpec
import qualified Parun.Codec.EntryPriceSpec
import qualified Parun.Codec.EntryRSpec
import qualified Parun.Codec.EntryRestrictionSpec
import qualified Parun.Codec.EntryRewriteSpec
import qualified Parun.Codec.EntryRidersSpec
import qualified Parun.Codec.EntryRunSpec
import qualified Parun.Codec.EntrySpec
import qualified Parun.Codec.EntryTriggeringSpec
import qualified Parun.Codec.EntryWindowSpec
import qualified Parun.Codec.EquipSpec
import qualified Parun.Codec.EventExpirySpec
import qualified Parun.Codec.EventGroupSpec
import qualified Parun.Codec.EventShapeSpec
import qualified Parun.Codec.EventTeamSpec
import qualified Parun.Codec.EventTeamTallySpec
import qualified Parun.Codec.ExcessDestinationSpec
import qualified Parun.Codec.ExchangeBlocksSpec
import qualified Parun.Codec.ExchangeSidesSpec
import qualified Parun.Codec.ExchangeValuesSpec
import qualified Parun.Codec.ExchangeZonesSpec
import qualified Parun.Codec.ExchangedValueSpec
import qualified Parun.Codec.ExertSpec
import qualified Parun.Codec.ExileCardsTotallingSpec
import qualified Parun.Codec.ExileFromGraveyardSpec
import qualified Parun.Codec.ExileHauntingSpec
import qualified Parun.Codec.ExileLinkSpec
import qualified Parun.Codec.ExileLookerSpec
import qualified Parun.Codec.ExileMarkSpec
import qualified Parun.Codec.ExileMaterialsSpec
import qualified Parun.Codec.ExilePermanentsSpec
import qualified Parun.Codec.ExilePlayPermissionSpec
import qualified Parun.Codec.ExileTopFromGraveyardSpec
import qualified Parun.Codec.ExiledPileSpec
import qualified Parun.Codec.ExiledToGraveyardSpec
import qualified Parun.Codec.ExpansionSpec
import qualified Parun.Codec.ExpendedSpec
import qualified Parun.Codec.ExpirySpec
import qualified Parun.Codec.ExploitTriggerSpec
import qualified Parun.Codec.ExploitedSpec
import qualified Parun.Codec.ExponentiationSpec
import qualified Parun.Codec.ExtraPhaseSpec
import qualified Parun.Codec.ExtraTurnPlacementSpec
import qualified Parun.Codec.ExtraTurnSpec
import qualified Parun.Codec.ExtraVotesSpec
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = do
  Parun.Codec.EnclosingEventSpec.spec s
  Parun.Codec.EntersTriggerSpec.spec s
  Parun.Codec.EntriesTriggerSpec.spec s
  Parun.Codec.EntryTriggeringSpec.spec s
  Parun.Codec.EntryBearerSpec.spec s
  Parun.Codec.DraftNoteSpec.spec s
  Parun.Codec.DraftNoteTallySpec.spec s
  Parun.Codec.ExploitTriggerSpec.spec s
  Parun.Codec.DamageDirectionSpec.spec s
  Parun.Codec.DamageEventSpec.spec s
  Parun.Codec.DamageIsSpec.spec s
  Parun.Codec.DamageExtentSpec.spec s
  Parun.Codec.DamageKindSpec.spec s
  Parun.Codec.DamageRecipientSpec.spec s
  Parun.Codec.DamageTriggerSpec.spec s
  Parun.Codec.DamagePartSpec.spec s
  Parun.Codec.DamagePatternSpec.spec s
  Parun.Codec.DamagePreventedSpec.spec s
  Parun.Codec.DamagedPartySpec.spec s
  Parun.Codec.DealtDamageToSpec.spec s
  Parun.Codec.DamageRewriteSpec.spec s
  Parun.Codec.DamageRSpec.spec s
  Parun.Codec.DamageTallySpec.spec s
  Parun.Codec.DaytimeSpec.spec s
  Parun.Codec.DealDamageSpec.spec s
  Parun.Codec.DeciderSpec.spec s
  Parun.Codec.DeckLimitSpec.spec s
  Parun.Codec.DraftBoosterSpec.spec s
  Parun.Codec.DeclarationTriggerSpec.spec s
  Parun.Codec.DeclaredRoleSpec.spec s
  Parun.Codec.DefendersAreSpec.spec s
  Parun.Codec.DefenseSpec.spec s
  Parun.Codec.DeferredLotSpec.spec s
  Parun.Codec.DefinedXSpec.spec s
  Parun.Codec.DelayedKindSpec.spec s
  Parun.Codec.DelayedTriggerSpec.spec s
  Parun.Codec.DepartureSpec.spec s
  Parun.Codec.DesignateSpec.spec s
  Parun.Codec.DesignationSpec.spec s
  Parun.Codec.DestroySpec.spec s
  Parun.Codec.DestructionCauseSpec.spec s
  Parun.Codec.DivideSpec.spec s
  Parun.Codec.DivisionBoundSpec.spec s
  Parun.Codec.DestructionRewriteSpec.spec s
  Parun.Codec.DestructionRSpec.spec s
  Parun.Codec.DevotionSpec.spec s
  Parun.Codec.DevotionColorsSpec.spec s
  Parun.Codec.DevourCountSpec.spec s
  Parun.Codec.DevourSpec.spec s
  Parun.Codec.DiceReadingSpec.spec s
  Parun.Codec.DieRollRewriteSpec.spec s
  Parun.Codec.DieRollRSpec.spec s
  Parun.Codec.DifferentInSpec.spec s
  Parun.Codec.DiscardCardsSpec.spec s
  Parun.Codec.DiscardCauseSpec.spec s
  Parun.Codec.DiscardMatchSpec.spec s
  Parun.Codec.DiscardedSpec.spec s
  Parun.Codec.DiscardSpec.spec s
  Parun.Codec.DiscardSubjectSpec.spec s
  Parun.Codec.DiscardTriggerSpec.spec s
  Parun.Codec.DiscardWaySpec.spec s
  Parun.Codec.DistinctOfSpec.spec s
  Parun.Codec.DoesNotUntapNextSpec.spec s
  Parun.Codec.DrawCountRewriteSpec.spec s
  Parun.Codec.DrawCountRSpec.spec s
  Parun.Codec.DrawRewriteSpec.spec s
  Parun.Codec.DrawKindSpec.spec s
  Parun.Codec.DrawRSpec.spec s
  Parun.Codec.DrawSpec.spec s
  Parun.Codec.DrewSpec.spec s
  Parun.Codec.DungeonRoomSpec.spec s
  Parun.Codec.DurationEventSpec.spec s
  Parun.Codec.DurationSpec.spec s
  Parun.Codec.DuringPhaseSpec.spec s
  Parun.Codec.EachCardFromAmongSpec.spec s
  Parun.Codec.EnteredZoneSpec.spec s
  Parun.Codec.EntryWindowSpec.spec s
  Parun.Codec.EachCardInGraveyardSpec.spec s
  Parun.Codec.EachCardInExiledPileSpec.spec s
  Parun.Codec.EachCardInHiddenZoneSpec.spec s
  Parun.Codec.EarlierChoicesSpec.spec s
  Parun.Codec.EchoSpec.spec s
  Parun.Codec.EffectSpec.spec s
  Parun.Codec.EmergeSpec.spec s
  Parun.Codec.EmperorsSpec.spec s
  Parun.Codec.EndedGameSpec.spec s
  Parun.Codec.EndingStepSpec.spec s
  Parun.Codec.EndTurnSignalSpec.spec s
  Parun.Codec.EnteringTogetherSpec.spec s
  Parun.Codec.EntryOriginSpec.spec s
  Parun.Codec.EntersWithSpec.spec s
  Parun.Codec.EntrantSpec.spec s
  Parun.Codec.EntryActSpec.spec s
  Parun.Codec.EntryAttackSpec.spec s
  Parun.Codec.EntryBlockSpec.spec s
  Parun.Codec.EntryHostSpec.spec s
  Parun.Codec.EntryControllerSpec.spec s
  Parun.Codec.EntryDivisionSpec.spec s
  Parun.Codec.EntryExtentSpec.spec s
  Parun.Codec.EntryFlipSpec.spec s
  Parun.Codec.EntryOptionSpec.spec s
  Parun.Codec.EntryPriceSpec.spec s
  Parun.Codec.EntryRestrictionSpec.spec s
  Parun.Codec.EntryRewriteSpec.spec s
  Parun.Codec.EntryRidersSpec.spec s
  Parun.Codec.EntryRunSpec.spec s
  Parun.Codec.EntryRSpec.spec s
  Parun.Codec.EntrySpec.spec s
  Parun.Codec.EquipSpec.spec s
  Parun.Codec.EventGroupSpec.spec s
  Parun.Codec.EventExpirySpec.spec s
  Parun.Codec.EventShapeSpec.spec s
  Parun.Codec.ExcessDestinationSpec.spec s
  Parun.Codec.ExchangeBlocksSpec.spec s
  Parun.Codec.ExchangedValueSpec.spec s
  Parun.Codec.ExchangeSidesSpec.spec s
  Parun.Codec.ExchangeValuesSpec.spec s
  Parun.Codec.ExchangeZonesSpec.spec s
  Parun.Codec.ExileCardsTotallingSpec.spec s
  Parun.Codec.ExiledPileSpec.spec s
  Parun.Codec.ExileFromGraveyardSpec.spec s
  Parun.Codec.ExileHauntingSpec.spec s
  Parun.Codec.EnlistedSpec.spec s
  Parun.Codec.EntryLinkSpec.spec s
  Parun.Codec.ExileLinkSpec.spec s
  Parun.Codec.ExileLookerSpec.spec s
  Parun.Codec.ExileMarkSpec.spec s
  Parun.Codec.ExertSpec.spec s
  Parun.Codec.ExileMaterialsSpec.spec s
  Parun.Codec.ExilePermanentsSpec.spec s
  Parun.Codec.ExilePlayPermissionSpec.spec s
  Parun.Codec.ExileTopFromGraveyardSpec.spec s
  Parun.Codec.ExpansionSpec.spec s
  Parun.Codec.ExpirySpec.spec s
  Parun.Codec.ExploitedSpec.spec s
  Parun.Codec.ExpendedSpec.spec s
  Parun.Codec.ExtraPhaseSpec.spec s
  Parun.Codec.ExtraTurnPlacementSpec.spec s
  Parun.Codec.ExtraTurnSpec.spec s
  Parun.Codec.ExtraVotesSpec.spec s
  Parun.Codec.DamageSourcesSpec.spec s
  Parun.Codec.DealtDamageSpec.spec s
  Parun.Codec.EventTeamSpec.spec s
  Parun.Codec.EventTeamTallySpec.spec s
  Parun.Codec.DrawRevealSpec.spec s
  Parun.Codec.DrawnUnderSpec.spec s
  Parun.Codec.ExiledToGraveyardSpec.spec s
  Parun.Codec.ExponentiationSpec.spec s
