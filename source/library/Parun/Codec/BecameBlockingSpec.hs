{-# LANGUAGE Safe #-}

module Parun.Codec.BecameBlockingSpec where

import qualified Data.Set as Set
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Parun.Codec.BecameBlocking as BecameBlocking
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BecameBlocking as BecameBlocking
import qualified Parun.Types.BlockProducer as BlockProducer
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BecameBlocking" $ do
  -- CR 509.1g. BOTH ids are an ObjectId, so the fixture names them differently
  -- on purpose: only an asymmetric case catches a codec that had the attacker
  -- blocking the blocker.
  Spec.it s "MkBecameBlocking, both keys" $
    CommonSpec.assertCodec
      s
      BecameBlocking.codec
      ( BecameBlocking.MkBecameBlocking
          { BecameBlocking.blocker = ObjectId.MkObjectId 1,
            BecameBlocking.attacker = ObjectId.MkObjectId 2,
            BecameBlocking.producer = BlockProducer.Declared,
            BecameBlocking.attackerWasBlocked = False,
            BecameBlocking.blockersBefore = Set.empty,
            BecameBlocking.blockerSnapshot = snapshot 1,
            BecameBlocking.attackerSnapshot = snapshot 2
          }
      )
      (" {\"blocker\":1,\"attacker\":2,\"blockerSnapshot\":" <> snapshotJson 1 <> ",\"attackerSnapshot\":" <> snapshotJson 2 <> "} ")
  -- CR 509.4's producer, the one that writes the key.
  Spec.it s "MkBecameBlocking, put onto the battlefield blocking" $
    CommonSpec.assertCodec
      s
      BecameBlocking.codec
      ( BecameBlocking.MkBecameBlocking
          { BecameBlocking.blocker = ObjectId.MkObjectId 1,
            BecameBlocking.attacker = ObjectId.MkObjectId 2,
            BecameBlocking.producer = BlockProducer.PutOntoBattlefield,
            BecameBlocking.attackerWasBlocked = False,
            BecameBlocking.blockersBefore = Set.empty,
            BecameBlocking.blockerSnapshot = snapshot 1,
            BecameBlocking.attackerSnapshot = snapshot 2
          }
      )
      (" {\"blocker\":1,\"attacker\":2,\"producer\":{\"type\":\"PutOntoBattlefield\"},\"blockerSnapshot\":" <> snapshotJson 1 <> ",\"attackerSnapshot\":" <> snapshotJson 2 <> "} ")
  -- CR 509.1h's flag and CR 509.3e's set, and the one producer that can carry
  -- either: an arrival at an attacker that was ALREADY blocked. The case above
  -- holds both clear while the other flag is set, which is what tells the three
  -- apart -- a codec that read any key into another field disagrees there. The
  -- set names an id that is neither of the other two, for the same reason the
  -- first case names two.
  Spec.it s "MkBecameBlocking, put onto the battlefield blocking an already-blocked attacker" $
    CommonSpec.assertCodec
      s
      BecameBlocking.codec
      ( BecameBlocking.MkBecameBlocking
          { BecameBlocking.blocker = ObjectId.MkObjectId 1,
            BecameBlocking.attacker = ObjectId.MkObjectId 2,
            BecameBlocking.producer = BlockProducer.PutOntoBattlefield,
            BecameBlocking.attackerWasBlocked = True,
            BecameBlocking.blockersBefore = Set.singleton (ObjectId.MkObjectId 3),
            BecameBlocking.blockerSnapshot = snapshot 1,
            BecameBlocking.attackerSnapshot = snapshot 2
          }
      )
      (" {\"blocker\":1,\"attacker\":2,\"producer\":{\"type\":\"PutOntoBattlefield\"},\"attackerWasBlocked\":true,\"blockersBefore\":[3],\"blockerSnapshot\":" <> snapshotJson 1 <> ",\"attackerSnapshot\":" <> snapshotJson 2 <> "} ")
  -- The effect road, whose producer carries the attacker's blockers after the
  -- effect: a fourth id, so a codec reading it into blockersBefore disagrees.
  Spec.it s "MkBecameBlocking, made to block by an effect" $
    CommonSpec.assertCodec
      s
      BecameBlocking.codec
      ( BecameBlocking.MkBecameBlocking
          { BecameBlocking.blocker = ObjectId.MkObjectId 1,
            BecameBlocking.attacker = ObjectId.MkObjectId 2,
            BecameBlocking.producer = BlockProducer.ByEffect (Set.singleton (ObjectId.MkObjectId 4)),
            BecameBlocking.attackerWasBlocked = True,
            BecameBlocking.blockersBefore = Set.singleton (ObjectId.MkObjectId 3),
            BecameBlocking.blockerSnapshot = snapshot 1,
            BecameBlocking.attackerSnapshot = snapshot 2
          }
      )
      (" {\"blocker\":1,\"attacker\":2,\"producer\":{\"type\":\"ByEffect\",\"value\":[4]},\"attackerWasBlocked\":true,\"blockersBefore\":[3],\"blockerSnapshot\":" <> snapshotJson 1 <> ",\"attackerSnapshot\":" <> snapshotJson 2 <> "} ")
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BecameBlocking.codec

-- CR 509.3f: each creature as it stood at the block.
snapshot :: Word.Word64 -> ObjectSnapshot.ObjectSnapshot
snapshot n = ObjectSnapshot.MkObjectSnapshot (ObjectId.MkObjectId n) ProjectedCharacteristicsSpec.testCharacteristics (Just (PlayerId.MkPlayerId 0)) (PlayerId.MkPlayerId 0) Zone.Battlefield Zone.Battlefield Set.empty

snapshotJson :: Word.Word64 -> String
snapshotJson n = "{\"object\":" <> show n <> ",\"characteristics\":" <> ProjectedCharacteristicsSpec.testCharacteristicsJson <> ",\"controller\":0,\"owner\":0,\"zone\":\"Battlefield\"}"
