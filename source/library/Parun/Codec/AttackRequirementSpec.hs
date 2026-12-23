{-# LANGUAGE Safe #-}

module Parun.Codec.AttackRequirementSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackRequirement as AttackRequirement
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AttackRequirement as AttackRequirement
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RequiredDefender as RequiredDefender
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackRequirement" $ do
  -- Curse of the Nightly Hunt's shape (CR 303.4m read through the enchanted
  -- player): AttachedPlayerControls, unlike BlockRequirement's Attached/Matching
  -- pair, since an attacking requirement's subject can be a whole controlled set.
  Spec.it s "MkAttackRequirement" $
    CommonSpec.assertCodec
      s
      AttackRequirement.codec
      (AttackRequirement.MkAttackRequirement (Affected.AttachedPlayerControls (Filter.HasCardType CardType.Creature)) Nothing Nothing Nothing CandidateScope.SameController RequirementArity.EachSubject)
      " {\"subject\":{\"type\":\"AttachedPlayerControls\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- Otarian Juggernaut's shape: CR 508.1d's second reading, "or that it attacks
  -- if some condition is met", written as an "as long as" clause (CR 611.3a)
  -- over the cards in the controller's graveyard.
  Spec.it s "a gated requirement" $
    CommonSpec.assertCodec
      s
      AttackRequirement.codec
      ( AttackRequirement.MkAttackRequirement
          (Affected.Matching Filter.IsSource)
          Nothing
          ( Just
              ( Condition.Compares
                  ( Compares.MkCompares
                      ( Quantity.Count
                          Count.MkCount
                            { Count.scope = Scope.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You)),
                              Count.filter = Filter.And [],
                              Count.aggregation = Aggregation.Members
                            }
                      )
                      Comparison.AtLeast
                      (Quantity.Literal 7)
                  )
              )
          )
          Nothing
          CandidateScope.SameController
          RequirementArity.EachSubject
      )
      " {\"subject\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"while\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Count\",\"value\":{\"aggregation\":{\"type\":\"Members\"},\"filter\":{\"type\":\"And\",\"value\":[]},\"scope\":{\"type\":\"InZone\",\"value\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}}}},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":7}}}} "
  -- Public Enemy's shape: CR 508.1d's OBJECT axis, which
  -- Parun.Types.ActiveAttackRequirement used to be the only carrier of.
  Spec.it s "a requirement naming whom to attack" $
    CommonSpec.assertCodec
      s
      AttackRequirement.codec
      ( AttackRequirement.MkAttackRequirement
          (Affected.Matching (Filter.HasCardType CardType.Creature))
          (Just RequiredDefender.ControllerOfAttached)
          Nothing
          Nothing
          CandidateScope.SameController
          RequirementArity.EachSubject
      )
      " {\"subject\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"object\":{\"type\":\"ControllerOfAttached\"}} "
  -- Seeker of Slaanesh's shape: CR 508.1d read as ONE requirement over every
  -- creature an opponent controls, obeyed by attacking with any one of them.
  Spec.it s "a group requirement" $
    CommonSpec.assertCodec
      s
      AttackRequirement.codec
      ( AttackRequirement.MkAttackRequirement
          (Affected.Matching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)]))
          Nothing
          Nothing
          Nothing
          CandidateScope.SameController
          RequirementArity.AnySubject
      )
      " {\"subject\":{\"type\":\"Matching\",\"value\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"Opponent\"}}]}},\"arity\":\"AnySubject\"} "
  -- War's Toll's shape: CR 508.1d's second reading where the condition is the
  -- declaration itself.
  Spec.it s "a requirement conditioned on an attack" $
    CommonSpec.assertCodec
      s
      AttackRequirement.codec
      ( AttackRequirement.MkAttackRequirement
          opponentsCreatures
          Nothing
          Nothing
          (Just opponentsCreatures)
          CandidateScope.SameController
          RequirementArity.EachSubject
      )
      " {\"subject\":{\"type\":\"Matching\",\"value\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"Opponent\"}}]}},\"ifAttacking\":{\"type\":\"Matching\",\"value\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"Opponent\"}}]}}} "
  -- Magnetic Web's shape: the same, with any named creature's attack obliging
  -- every subject creature, whoever controls it (CR 805.10b).
  Spec.it s "a requirement conditioned on any controller's attack" $
    CommonSpec.assertCodec
      s
      AttackRequirement.codec
      ( AttackRequirement.MkAttackRequirement
          opponentsCreatures
          Nothing
          Nothing
          (Just opponentsCreatures)
          CandidateScope.EveryCandidate
          RequirementArity.EachSubject
      )
      " {\"subject\":{\"type\":\"Matching\",\"value\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"Opponent\"}}]}},\"ifAttacking\":{\"type\":\"Matching\",\"value\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"Opponent\"}}]}},\"ifAttackingAmong\":\"EveryCandidate\"} "
  Spec.it s "rejects ifAttackingAmong without ifAttacking" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode AttackRequirement.codec =<< Common.parse (Text.pack "{\"subject\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"ifAttackingAmong\":\"EveryCandidate\"}")))
      "expected a decode failure"
  Spec.it s "rejects ifAttacking beside an object" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode AttackRequirement.codec =<< Common.parse (Text.pack "{\"subject\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"ifAttacking\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"object\":{\"type\":\"ControllerOfAttached\"}}")))
      "expected a decode failure"
  Spec.it s "rejects ifAttacking beside AnySubject" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode AttackRequirement.codec =<< Common.parse (Text.pack "{\"subject\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"ifAttacking\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"arity\":\"AnySubject\"}")))
      "expected a decode failure"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttackRequirement.codec

opponentsCreatures :: Affected.Affected
opponentsCreatures = Affected.Matching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)])
