{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}

-- | The line protocol: each prompt a seat answers goes out as one JSON line
-- (a 'Request.Request') and its answer comes back as one, read through
-- 'Reply.shapeOf'. An object is spelled @"$"@ and its id, a player by its id.
module Parun.Play.Protocol where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.Reference as Codec.Reference
import qualified Parun.Codec.Reply as Codec.Reply
import qualified Parun.Codec.Request as Codec.Request
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Offered as Offered
import qualified Parun.Engine.PlayerView as PlayerView
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Wording as Wording
import qualified Parun.Scenario.Prompt as Scenario.Prompt
import qualified Parun.Scenario.PromptOffer as PromptOffer
import qualified Parun.Scenario.Reply as Reply
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BuybackDecision as BuybackDecision
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.CostStep as CostStep
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.EntwineDecision as EntwineDecision
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.Label as Label
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Reference as Reference
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone
import qualified Text.Read as Read

-- | Answers each prompt a seat answers with the reply `send` gets for its
-- request (over lines through 'viaLines'), asking
-- again with the problem until the reply reads, is on offer and `judge` lets
-- it stand; every other prompt goes to `fallback`. `judge` is what the host
-- refuses that the engine cannot, with why (Parun.Play.Game.judgingNames).
over :: (Monad m) => (forall r. Asked.Asked GameState.GameState r -> r -> m (Either Text.Text r)) -> (Request.Request -> m (Either Text.Text R.Reply)) -> Answerer.Answerer (Asked.Asked GameState.GameState) m -> Answerer.Answerer (Asked.Asked GameState.GameState) m
over judge send fallback = Answerer.MkAnswerer $ \asked -> case requestFor asked of
  Nothing -> Answerer.unwrap fallback asked
  Just request ->
    let go pending = do
          sent <- send pending
          -- A withdrawal is on no offer, by design (withdrawalOf).
          let offered reply
                | Just reply == Question.withdraw (Request.question request) = decodeAnswer (Asked.prompt asked) reply
                | otherwise = decodeAnswer (Asked.prompt asked) reply >>= onOffer (Question.offer (Request.question request)) (Asked.prompt asked)
          judged <-
            either (pure . Left) (judge asked) $
              sent >>= offered >>= lawful named (Asked.game asked) (Asked.prompt asked)
          either (\problem -> go pending {Request.problem = Just problem}) pure judged
        named = maybe (const (Text.pack "a creature")) Wording.named (Request.view request)
     in go request

-- | An answer the prompt offers, amounts within the bounds `offer` states
-- where it asks for an amount per item (amountsFit). The engine reads one it
-- does not with a fallback of its own, which would choose for the player.
-- ProtocolSpec's Novijen Sages case is the proof.
onOffer :: R.Reply -> Prompt.Prompt r -> r -> Either Text.Text r
onOffer offer prompt answer
  | not (Offered.withinOffer prompt answer) = Left (Text.pack "not an answer the prompt offers")
  | Just caps <- field "amounts" offer,
    not (maybe False (amountsFit offer) (amountsIn caps (encodeAnswer prompt answer))) =
      Left (Text.pack "amounts outside the bounds the prompt states")
  | otherwise = Right answer

-- | An answer the rules let stand: an illegal declaration of attackers (CR
-- 508.1c, 508.1d) or blockers (CR 509.1b, 509.1c) is refused with why, where
-- the engine's rewind would ask again with no reason and degrade a repeat to a
-- declaration the player did not make. Attackers are judged before CR 508.1b's
-- announcements, so refused only where no announcement makes them legal; the
-- engine then offers only announcements that keep them legal
-- (Combat.attemptAttackDeclaration). ProtocolSpec's Wind Drake, Bonded
-- Construct, Jace Beleren and Alluring Siren cases are the proof.
--
-- A part of a team's one combined declaration (CR 805.10b, 805.10d), offered
-- fewer creatures than the whole (Combat.declarationParts), is judged only on
-- CR 509.1b's pairwise restrictions, the one thing it breaks alone; the
-- engine judges the combined declaration and rewinds it, telling every
-- chooser why. ProtocolSpec's two "a part of a team's one combined" cases are
-- the proof.
--
-- A band CR 702.22c or 702.22d does not allow is refused too, where the engine
-- would drop it (Combat.legalBand). ProtocolSpec's Benalish Hero case is the
-- proof.
lawful :: (ObjectId.ObjectId -> Text.Text) -> GameState.GameState -> Prompt.Prompt r -> r -> Either Text.Text r
lawful named gs prompt answer =
  let blocksRefused forbidden = Text.pack "the declaration of blockers is illegal" <> foldMap (\(blocker, attacker) -> Text.pack ": " <> named blocker <> Text.pack " can't block " <> named attacker) (Maybe.listToMaybe forbidden)
      wholeBlock candidates pid = Set.fromList (fmap fst candidates) == Set.fromList (fmap fst (Combat.declarableBlockers pid gs))
   in case prompt of
        Prompt.DeclareAttackers _ pid offered
          | Set.fromList offered == Combat.couldAttack pid gs,
            not (Combat.attackCreaturesAllowed pid (\_ _ -> True) answer gs) ->
              Left (Text.pack "the declaration of attackers is illegal")
        Prompt.DeclareBlockers _ pid candidates _
          | wholeBlock candidates pid, not (Combat.legalBlockDeclaration pid answer gs) -> Left (blocksRefused (Combat.forbiddenBlocks pid answer gs))
          | not (wholeBlock candidates pid), forbidden@(_ : _) <- Combat.forbiddenBlocks pid answer gs -> Left (blocksRefused forbidden)
        Prompt.DeclareBands _ _ attackers
          | Just why <- bandRefused named (Map.fromList attackers) answer gs -> Left (Text.pack "the declaration of bands is illegal: " <> why)
        _ -> Right answer

-- | Why the first illegal band among these is one, given what each attacker
-- attacks, or Nothing where all are legal (CR 702.22c, 702.22d).
bandRefused :: (ObjectId.ObjectId -> Text.Text) -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> [Set.Set ObjectId.ObjectId] -> GameState.GameState -> Maybe Text.Text
bandRefused named targets bands gs =
  let memberships = Map.fromListWith (+) (fmap (\oid -> (oid, 1 :: Natural.Type.Natural)) (foldMap Set.toList bands))
      why band
        | Set.size band < 2 = Text.pack "a band needs at least two creatures"
        | Set.size (Set.map (\oid -> Map.lookup oid targets) band) > 1 = members band <> Text.pack " aren't attacking the same thing"
        | otherwise = members band <> Text.pack " can't band together"
      members = Wording.listing . fmap named . Set.toList
   in case Foldable.find (\band -> not (Combat.legalBand targets band gs)) bands of
        Just band -> Just (why band)
        Nothing -> fmap (\(oid, _) -> named oid <> Text.pack " can't be in more than one band") (Map.lookupMin (Map.filter (> 1) memberships))

-- | One line: no newline inside it, and none after.
render :: Request.Request -> Text.Text
render = Common.render . Codec.encode Codec.Request.codec

-- | A seat's side of the protocol as values: each request, and Nothing at the
-- end of input or else its reply, Left where the reply does not read. A
-- client in the engine's process answers so, skipping the lines' JSON.
type Exchange m = Request.Request -> m (Maybe (Either Text.Text R.Reply))

-- | Each request sent to its question's seat's exchange in `seats`, the rest
-- to `others`: the web client's page, and each seat a guest plays from
-- another browser (Parun.Web.Link.remote).
bySeat :: Map.Map PlayerId.PlayerId (Exchange m) -> Exchange m -> Exchange m
bySeat seats others request = Map.findWithDefault others (Question.seat (Request.question request)) seats request

-- | A game picked up where it left off: each request answered from `stored`
-- while it has a reply, the request passed to `replayed` meanwhile, then by
-- `live`, each reply that reads passed to `kept`. A game from the same seed
-- with the same replies asks the same requests (Game.run is pure), so the
-- replies kept so far are the whole game. RemoteSeatSpec's resumed game is
-- the proof.
resumed :: (Monad m) => m (Maybe R.Reply) -> (Request.Request -> m ()) -> (R.Reply -> m ()) -> Exchange m -> Exchange m
resumed stored replayed kept live request = do
  next <- stored
  case next of
    Just reply -> replayed request >> pure (Just (Right reply))
    Nothing -> do
      answered <- live request
      Foldable.for_ answered (either (const (pure ())) kept)
      pure answered

-- | An exchange over lines: each request rendered, and its reply line read.
overLines :: (Functor m) => (Text.Text -> m (Maybe Text.Text)) -> Exchange m
overLines send = fmap (fmap readReply) . send . render

-- | What 'over' sends through, over lines that never end.
viaLines :: (Functor m) => (Text.Text -> m Text.Text) -> Request.Request -> m (Either Text.Text R.Reply)
viaLines send = fmap readReply . send . render

-- | A reply line's reply, or why it does not read.
readReply :: Text.Text -> Either Text.Text R.Reply
readReply line = Common.parse line >>= Codec.Reply.fromValue

-- | What the seat answering this prompt is sent, or Nothing for a prompt no
-- seat answers.
requestFor :: Asked.Asked GameState.GameState r -> Maybe Request.Request
requestFor asked =
  fmap
    (\question -> Request.MkRequest (Just (PlayerView.viewFor (Viewpoint.Seat (Question.seat question)) (Asked.game asked))) question Nothing (depthOf asked))
    (questionOf (Asked.game asked) (Asked.prompt asked))

-- | CR 730.1a: how many games the question's game is nested inside, 0 for the
-- main game's (Request.depth).
depthOf :: Asked.Asked g r -> Natural.Type.Natural
depthOf = Natural.length . Asked.enclosing

questionOf :: GameState.GameState -> Prompt.Prompt r -> Maybe Question.Question
questionOf gs prompt =
  fmap
    (\seat -> Question.MkQuestion seat (Scenario.Prompt.kindOf prompt) (PromptOffer.offerOf namer gs prompt) (Monad.mfilter (\subject -> subject /= seat && Decide.deciderFor subject gs == Decider.MkDecider seat) (AskedOf.subjectOf prompt)) (fmap (encodeAnswer prompt) (withdrawalOf gs prompt)))
    (AskedOf.deciderOf prompt)

-- | CR 734.1: the answer that takes back the spell being cast or the ability
-- being activated (Parun.Engine.Event.Caused.announcing), at a prompt of its own
-- announcement where one does: one the cast's (Parun.Engine.Cast) or
-- activation's (Parun.Engine.Activate) own gate refuses, so CR 601.2e (602.2b)
-- rewinds the announcement. For CR 601.2c's targets it is the object itself,
-- which CR 115.5 makes an illegal target, and for their count one past every
-- recipient offered (Parun.Engine.Target.askChooser); for CR 601.2d's
-- division, none (Parun.Engine.Target.announceDivision); for CR 601.2b's modes,
-- one past every legal mode (CR 700.2a); for its cost, CR 118.6's unpayable
-- one, offered only at that announcement (CostStep.Announcement) and not at a
-- substitute its payment asks; for a splice, the first card offered twice (CR
-- 702.47b); for entwine (CR 702.42a), buyback (CR 702.27a), an optional cost's
-- count (CR 702.33a, 702.33c) and a variable's value (CR 107.3a), their typed
-- withdrawal; and for CR 601.2h's mana payment, shutting the window short
-- where nothing else could pay (Prompt.ChooseManaSource's last field), and not
-- at a nested mana ability's own payment. Offered only to the announcing
-- player's own choice: another chooser's (Parun.Types.TargetSlot's `chooser`,
-- CR 700.2e's mode chooser) is not theirs to withdraw; and for a variable,
-- only to the spell's or ability's own, on the stack, and not to a mana
-- ability's or a special action's X its payment asks.
--
-- A spell an effect makes its caster cast (Scratch.mustCast, CR 608.2g) is not
-- theirs to take back, but for its mana payment: activating mana abilities is
-- never mandatory (CR 118.3c; Wild Evocation's ruling of 2010-08-15).
withdrawalOf :: GameState.GameState -> Prompt.Prompt r -> Maybe r
withdrawalOf gs prompt =
  let controls pid oid = Projection.View.controllerOf oid gs == Just pid
      own pid oid = controls pid oid && Set.notMember oid (Scratch.mustCast (GameState.scratch gs))
   in if Maybe.isNothing (Scratch.keptFaceDown (GameState.scratch gs))
        then Nothing
        else case prompt of
          Prompt.ChooseTargets _ chooser oid slots
            | own chooser oid,
              Just slot <- Set.lookupMin (Map.keysSet slots) ->
                Just (Map.singleton slot (Set.singleton (Recipient.ToObject oid)))
          Prompt.AnnounceTargets _ chooser oid offers
            | own chooser oid,
              Just (slot, (_, legal)) <- Map.lookupMin offers ->
                Just (Map.singleton slot (Natural.length legal + 1))
          Prompt.ChooseDivision _ divider oid _ _
            | own divider oid -> Just Map.empty
          Prompt.ChooseModes _ chooser oid legal _
            | own chooser oid ->
                Just (Seq.singleton (ModeIndex.MkModeIndex (maybe 0 ((+ 1) . ModeIndex.unwrap) (Set.lookupMax legal))))
          Prompt.ChooseCost _ caster oid _ _ CostStep.Announcement
            | own caster oid -> Just CandidateCost.unpayable
          Prompt.ChooseManaSource _ payer _ _ (Just oid)
            | controls payer oid -> Just Nothing
          Prompt.ChooseSplice _ caster oid ((card, _) : _)
            | own caster oid -> Just [card, card]
          Prompt.ChooseKicker _ caster oid _ _ _
            | own caster oid -> Just KickerDecision.Withdraws
          Prompt.ChooseX _ caster oid _ _ _
            | own caster oid && Game.zoneOf oid gs == Just Zone.Stack -> Just XDecision.Withdraws
          Prompt.ChooseEntwine _ caster oid _
            | own caster oid -> Just EntwineDecision.Withdraws
          Prompt.ChooseBuyback _ caster oid _
            | own caster oid -> Just BuybackDecision.Withdraws
          _ -> Nothing

decodeAnswer :: Prompt.Prompt r -> R.Reply -> Either Text.Text r
decodeAnswer prompt = resolve . Reply.decode (Reply.shapeOf prompt)

encodeAnswer :: Prompt.Prompt r -> r -> R.Reply
encodeAnswer prompt = Reply.encode (Reply.shapeOf prompt) namer

namer :: Reply.Namer
namer =
  Reply.MkNamer
    (Reference.Labelled . Label.MkLabel . Text.pack . show . ObjectId.unwrap)
    (Label.MkLabel . Text.pack . show . PlayerId.unwrap)

resolve :: Reply.Needs a -> Either Text.Text a
resolve needs = case needs of
  Reply.Done a -> Right a
  Reply.Failed problem -> Left problem
  Reply.NeedObject reference k -> case reference of
    Reference.Labelled label | Just n <- idOf label >>= Natural.toWord64 -> resolve (k (ObjectId.MkObjectId n))
    _ -> Left (Text.pack "expected $ and an object's id but got " <> Codec.Reference.toText reference)
  Reply.NeedPlayer label k -> case idOf label of
    Just n -> resolve (k (PlayerId.MkPlayerId n))
    Nothing -> Left (Text.pack "expected a player's id but got " <> Label.unwrap label)

idOf :: Label.Label -> Maybe Natural.Type.Natural
idOf label =
  let t = Label.unwrap label
   in if not (Text.null t) && Text.all Char.isDigit t then Read.readMaybe (Text.unpack t) else Nothing

-- | CR 103.1: the seat this seat chooses to take the first turn, of `seats`
-- in turn order, asked over the line before the game begins, so with no
-- view; asked again with the problem until the reply is one offered. Between
-- two seats it is PlayOrDraw, Play or Draw; among more, ChooseStarter, a
-- seat's id. Nothing at the end of input.
playOrDraw :: (Monad m) => Exchange m -> PlayerId.PlayerId -> NonEmpty.NonEmpty PlayerId.PlayerId -> m (Maybe PlayerId.PlayerId)
playOrDraw send seat seats =
  let (kind, choices, expected)
        | Foldable.length seats <= 2 = (Text.pack "PlayOrDraw", [(Text.pack "Play", seat), (Text.pack "Draw", next)], Text.pack "expected Play or Draw")
        | otherwise = (Text.pack "ChooseStarter", fmap (\pid -> (Text.pack (show (PlayerId.unwrap pid)), pid)) (NonEmpty.toList seats), Text.pack "expected a seat's id")
      next = nextSeat seat seats
      question = Question.MkQuestion seat kind (R.Array (fmap (R.Text . fst) choices)) Nothing Nothing
      go problem = do
        sent <- send (Request.MkRequest Nothing question problem 0)
        case fmap (>>= chosen) sent of
          Nothing -> pure Nothing
          Just (Right pid) -> pure (Just pid)
          Just (Left again) -> go (Just again)
      chosen reply = case reply of
        R.Text word | Just pid <- lookup word choices -> Right pid
        _ -> Left expected
   in go Nothing

-- | The seat after `seat` in turn order among `seats`, the first after the
-- last.
nextSeat :: (Eq a) => a -> NonEmpty.NonEmpty a -> a
nextSeat seat seats = case drop 1 (NonEmpty.dropWhile (/= seat) seats) of
  after : _ -> after
  [] -> NonEmpty.head seats

-- | Each amount an amount-per-item offer asks for (amounts), in order: the
-- keys leading to it, an index for an item of a list, and the most it takes.
amountLeaves :: R.Reply -> [([Either Natural.Type.Natural R.Reply], Natural.Type.Natural)]
amountLeaves reply = case reply of
  R.Array items
    | Foldable.all (Maybe.isJust . naturalOf) items ->
        ( do
            (i, Just n) <- zip [0 ..] (fmap naturalOf items)
            pure ([Left i], n)
        )
    | otherwise -> do
        R.Array [key, value] <- items
        (path, n) <- amountLeaves value
        pure (Right key : path, n)
  _ -> foldMap (\n -> [([], n)]) (naturalOf reply)

-- | An answer's amounts in the order amountLeaves lists the offer's `caps`,
-- none where the answer leaves an item out; Nothing where it names one the
-- offer does not.
amountsIn :: R.Reply -> R.Reply -> Maybe [Natural.Type.Natural]
amountsIn caps answer =
  let paths = fmap fst (amountLeaves caps)
      given = amountLeaves answer
   in if Foldable.all ((\x -> Foldable.elem x paths) . fst) given then Just (fmap (\path -> Maybe.fromMaybe 0 (lookup path given)) paths) else Nothing

-- | Whether amounts, one per item of the offer's @"amounts"@ in amountLeaves'
-- order, fit the offer (amounts): each at most its cap and at least its floor,
-- adding up within the least and most, or to none where "orNone" says so, from
-- one permanent where "fromOne" does, of one kind where "oneKind" does, and
-- each kind within its tally under "counters". The web client's reader and
-- onOffer both ask it.
amountsFit :: R.Reply -> [Natural.Type.Natural] -> Bool
amountsFit offer typed =
  let leaves = foldMap amountLeaves (field "amounts" offer)
      floors = foldMap amountLeaves (field "floors" offer)
      floorOf path = Maybe.fromMaybe 0 (lookup path floors)
      supply = foldMap (Maybe.mapMaybe entryOf) (field "counters" offer >>= arrayOf)
      oneKind = field "oneKind" offer >>= naturalOf
      chosen = do
        ((path, _), n) <- zip leaves typed
        Monad.guard (n > 0)
        pure (path, n)
      spent = Foldable.sum typed
      kinds = ListUtils.nubOrd (Maybe.mapMaybe (lastKey . fst) chosen)
      firstKey path = case path of
        Right k : _ -> Just k
        _ -> Nothing
      lastKey path = case reverse path of
        Right k : _ -> Just k
        _ -> Nothing
   in Foldable.length typed == Foldable.length leaves
        && Foldable.and (zipWith (\(path, cap) n -> n <= cap && n >= floorOf path) leaves typed)
        && (Foldable.all (spent >=) (field "least" offer >>= naturalOf) || (spent == 0 && field "orNone" offer == Just (R.Boolean True)))
        && Foldable.all (spent <=) (field "most" offer >>= naturalOf)
        && (field "fromOne" offer /= Just (R.Boolean True) || Foldable.length (ListUtils.nubOrd (Maybe.mapMaybe (firstKey . fst) chosen)) <= 1)
        && Foldable.all (\n -> case kinds of [kind] -> spent == min n (maybe 0 snd (Foldable.find ((== kind) . fst) supply)); _ -> False) oneKind
        && Foldable.all
          ( \(kind, held) ->
              Foldable.sum
                (fmap snd (filter (\(path, _) -> lastKey path == Just kind) chosen))
                <= held
          )
          supply

field :: String -> R.Reply -> Maybe R.Reply
field key reply = case reply of
  R.Object pairs -> List.lookup (Text.pack key) pairs
  _ -> Nothing

arrayOf :: R.Reply -> Maybe [R.Reply]
arrayOf reply = case reply of
  R.Array xs -> Just xs
  _ -> Nothing

-- | A map's entry, as the line protocol writes one.
entryOf :: R.Reply -> Maybe (R.Reply, Natural.Type.Natural)
entryOf reply = case reply of
  R.Array [key, value] -> fmap ((,) key) (naturalOf value)
  _ -> Nothing

naturalOf :: R.Reply -> Maybe Natural.Type.Natural
naturalOf reply = case reply of
  R.Number n -> Integer.toNatural n
  _ -> Nothing
