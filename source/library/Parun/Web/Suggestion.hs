{-# LANGUAGE Safe #-}

-- | What the search bot would do (Parun.Play.Advice), in the words the
-- question's own form gives that answer (Parun.Web.Question).
module Parun.Web.Suggestion where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Offer as Offer
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Question as Web.Question

-- | The reply to the request, in words, each object's Oracle text in `texts`:
-- an action, a declaration, targets or a division by what it names, an order
-- or a pile by its items, any other by the button that answers so, else by
-- the options it holds.
worded :: Naming.Naming -> Map.Map ObjectId.ObjectId [Text.Text] -> Request.Request -> R.Reply -> Text.Text
worded naming texts request reply = case Request.view request of
  Nothing -> Offer.plainName reply
  Just shown -> Maybe.fromMaybe (Offer.optionName naming shown reply) (Foldable.asum [named naming texts request shown reply, pressed naming texts request reply, picks naming request shown reply])

-- | A reply its button alone would not say, or that has none, by the kind of
-- question.
named :: Naming.Naming -> Map.Map ObjectId.ObjectId [Text.Text] -> Request.Request -> PlayerView.PlayerView -> R.Reply -> Maybe Text.Text
named naming texts request shown reply =
  let question = Request.question request
      offer = Question.offer question
      card = Web.Question.inSentence . Offer.listedName naming shown
      recipient r = Web.Question.inSentence (Web.Question.asSeat naming shown (Offer.recipientPlayer r) (Offer.recipientName naming shown r))
      at :: [a] -> R.Reply -> Maybe a
      at items index = Protocol.naturalOf index >>= Natural.toInt >>= \i -> Maybe.listToMaybe (drop i items)
      pairs = Protocol.arrayOf reply >>= traverse (\pair -> case pair of R.Array [key, value] -> Just (key, value); _ -> Nothing)
      -- What is listed first to last, an item at a time.
      inOrder = Text.intercalate (Text.pack ", then ")
      said phrase items = if Foldable.null items then Nothing else Just (Text.pack phrase <> Wording.listing items)
   in case Text.unpack (Question.kind question) of
        "ChooseAction" -> do
          option <- Protocol.arrayOf offer >>= \options -> at options reply
          Just (Web.Question.actionLabel naming texts shown option)
        "DeclareAttackers" -> Protocol.arrayOf reply >>= said "Attack with " . fmap card
        "DeclareBlockers" -> do
          blocks <- pairs
          Monad.guard (not (Foldable.null blocks))
          Just (Text.intercalate (Text.pack "; ") (fmap (\(blocker, blocked) -> Offer.listedName naming shown blocker <> Text.pack " blocks " <> Wording.listing (foldMap (fmap card) (Protocol.arrayOf blocked))) blocks))
        "ChooseTargets" -> pairs >>= said "Target " . foldMap (foldMap (fmap recipient) . Protocol.arrayOf . snd)
        kind | Foldable.elem kind ["AssignCombatDamage", "ChooseDivision"] -> do
          given <- pairs >>= traverse (\(to, amount) -> fmap ((,) to) (Protocol.naturalOf amount))
          said "" (fmap (\(to, n) -> Text.pack (show n <> " to ") <> recipient to) given)
        "ChooseCardName" -> Offer.textOf reply
        _
          | Just (_, items) <- Web.Question.ordering naming request -> Protocol.arrayOf reply >>= traverse (at (fmap snd items)) >>= Just . inOrder
          | Just ((_, other), _) <- Web.Question.piles request,
            R.Array [away, top] <- reply ->
              let pile label cards = if Foldable.null cards then [] else [label <> Text.pack ": " <> inOrder (fmap card cards)]
               in Just (Text.intercalate (Text.pack "; ") (foldMap (pile (Text.pack "Top")) (Protocol.arrayOf top) <> foldMap (pile other) (Protocol.arrayOf away)))
          | otherwise -> Nothing

-- | The words on the form's button that answers so (Web.Question.control).
pressed :: Naming.Naming -> Map.Map ObjectId.ObjectId [Text.Text] -> Request.Request -> R.Reply -> Maybe Text.Text
pressed naming texts request reply =
  let buttons = foldMap (Html.elements (Text.pack "button")) (Web.Question.form naming request texts Set.empty Nothing Text.empty)
      answers html = case html of
        Html.MkText _ -> False
        Html.MkElement node ->
          Maybe.isJust (Html.propertyOf (Text.pack "data-pending") node)
            && Foldable.any (\a -> case a of Attribute.MkOn _ event -> event == Web.Question.MkAnswer reply; Attribute.MkProperty _ _ -> False) (Html.attributes node)
   in Html.spoken <$> Foldable.find answers buttons

-- | A list of options picked from one group (Web.Question.picker), by their
-- labels there.
picks :: Naming.Naming -> Request.Request -> PlayerView.PlayerView -> R.Reply -> Maybe Text.Text
picks naming request shown reply = do
  chooser <- Web.Question.picker naming request
  [group] <- Just (Web.Question.groups chooser)
  picked <- Protocol.arrayOf reply
  let label option = Maybe.fromMaybe (Offer.optionName naming shown option) (lookup option (Web.Question.options group))
      none = Web.Question.send chooser 0
  Just $ case fmap label picked of
    [] -> if none == Text.pack "Done" then Text.pack "None" else none
    first : rest -> Wording.listing (first : fmap Web.Question.inSentence rest)
