{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Scenario.Reply: the answer shapes a prompt's answer decodes
-- through and encodes back to.
module Parun.ReplySpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Scenario.Reply as Reply
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Label as Label
import qualified Parun.Types.LearnMode as LearnMode
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Reference as Reference
import qualified Parun.Types.Reply as R
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.StickerRef as StickerRef

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s _ = Spec.describe s "Reply" $ do
  Spec.it s "an action is answered by its position in the offer" $ do
    Spec.assertEqWith s "decoded" (done (Reply.decode (Reply.shapeOf choose) (R.Number 1))) (Just tap)
    Spec.assertEqWith s "encoded" (Reply.encode (Reply.shapeOf choose) unnamed tap) (R.Number 1)
  Spec.it s "an index past the offer fails rather than wrapping" $
    Spec.assertEqWith s "failed" (failure (Reply.decode (Reply.shapeOf choose) (R.Number 2))) (Just (Text.pack "expected an index below 2"))
  Spec.it s "a learn mode may be declined with null" $
    Spec.assertEqWith s "declined" (done (Reply.decode (Reply.shapeOf learn) R.Null)) (Just Nothing)
  -- One Prompt.ChooseVote over each kind of listed choice, its answer spelled
  -- as that kind's own: a word as itself, a player as a seat label, an object
  -- as a reference.
  Spec.it s "a vote's choice is answered as its kind's own answer, both ways" $ do
    let time = BallotChoice.ForWord (SlotName.MkSlotName (Text.pack "time"))
        knowledge = BallotChoice.ForWord (SlotName.MkSlotName (Text.pack "knowledge"))
        bob = BallotChoice.ForPlayer S.bob
        carol = BallotChoice.ForPlayer S.carol
        wall = BallotChoice.ForObject (ObjectId.MkObjectId 3)
        piker = BallotChoice.ForObject (ObjectId.MkObjectId 7)
        trip offered choice = resolving (Reply.decode (Reply.shapeOf (vote offered)) (Reply.encode (Reply.shapeOf (vote offered)) naming choice))
    Spec.assertEqWith s "a word is spelled as itself" (Reply.encode (Reply.shapeOf (vote (time :| [knowledge]))) naming (Just knowledge)) (R.Text (Text.pack "knowledge"))
    Spec.assertEqWith s "a player is spelled as their seat label" (Reply.encode (Reply.shapeOf (vote (bob :| [carol]))) naming (Just carol)) (R.Text (Text.pack "seat2"))
    Spec.assertEqWith s "each kind decodes back to the choice it encoded" (fmap (uncurry trip) [(time :| [knowledge], Just knowledge), (bob :| [carol], Just carol), (wall :| [piker], Just piker)]) [Just (Just knowledge), Just (Just carol), Just (Just piker)]
    Spec.assertEqWith s "no ballot is null, both ways" (fmap (\offered -> (Reply.encode (Reply.shapeOf (vote offered)) naming Nothing, trip offered Nothing)) [time :| [knowledge], wall :| [piker]]) (replicate 2 (R.Null, Just Nothing))
  Spec.it s "CR 123.3a a sticker's owner is spelled as their seat label, both ways" $ do
    let ref = StickerRef.MkStickerRef {StickerRef.owner = S.bob, StickerRef.sheet = 1, StickerRef.kind = StickerKind.Name, StickerRef.index = 2}
        sticker = Prompt.ChooseSticker (Decider.MkDecider S.bob) S.bob (ObjectId.MkObjectId 7) (ref :| [])
        encoded = Reply.encode (Reply.shapeOf sticker) naming ref
    Spec.assertEqWith s "the owner is bob's label" (case encoded of R.Object fields -> lookup (Text.pack "owner") fields; _ -> Nothing) (Just (R.Text (Text.pack "seat1")))
    Spec.assertEqWith s "it decodes back to the sticker" (resolving (Reply.decode (Reply.shapeOf sticker) encoded)) (Just ref)

choose :: Prompt.Prompt Action.Action
choose = Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass, tap]

tap :: Action.Action
tap = Action.ActivateManaAbility (ObjectId.MkObjectId 7)

learn :: Prompt.Prompt (Maybe LearnMode.LearnMode)
learn = Prompt.ChooseLearn (Decider.MkDecider S.alice) S.alice (ObjectId.MkObjectId 7) (minBound :| [maxBound])

vote :: NonEmpty.NonEmpty (BallotChoice.BallotChoice ObjectId.ObjectId) -> Prompt.Prompt (Maybe (BallotChoice.BallotChoice ObjectId.ObjectId))
vote offered = Prompt.ChooseVote (Decider.MkDecider S.alice) S.alice (ObjectId.MkObjectId 9) offered True

-- Names a seat "seat" plus its index and an object by a label of its id, and
-- resolves both back, as a run would.
naming :: Reply.Namer
naming =
  Reply.MkNamer
    (Reference.Labelled . Label.MkLabel . Text.pack . ("object" <>) . show . ObjectId.unwrap)
    (Label.MkLabel . Text.pack . ("seat" <>) . show . PlayerId.unwrap)

resolving :: Reply.Needs a -> Maybe a
resolving needs = case needs of
  Reply.Done a -> Just a
  Reply.Failed _ -> Nothing
  Reply.NeedObject (Reference.Labelled label) k -> resolving (k (ObjectId.MkObjectId (read (drop 6 (Text.unpack (Label.unwrap label))))))
  Reply.NeedObject _ _ -> Nothing
  Reply.NeedPlayer label k -> resolving (k (PlayerId.MkPlayerId (read (drop 4 (Text.unpack (Label.unwrap label))))))

unnamed :: (Stack.HasCallStack) => Reply.Namer
unnamed = Reply.MkNamer (const (error "no object")) (const (error "no player"))

done :: Reply.Needs a -> Maybe a
done needs = case needs of
  Reply.Done a -> Just a
  _ -> Nothing

failure :: Reply.Needs a -> Maybe Text.Text
failure needs = case needs of
  Reply.Failed problem -> Just problem
  _ -> Nothing
