{-# LANGUAGE Safe #-}

-- | Reading a request's offer: the options it lists and the names a client
-- shows them by, from the seat's view. Shared by every client of the line
-- protocol; how a client asks and reads an answer is its own.
module Parun.Play.Offer where

import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.Card as Codec.Card
import qualified Parun.Codec.Cost as Codec.Cost
import qualified Parun.Codec.CostComponent as Codec.CostComponent
import qualified Parun.Codec.CounterKind as Codec.CounterKind
import qualified Parun.Codec.EntryOption as Codec.EntryOption
import qualified Parun.Codec.FaceDownReason as Codec.FaceDownReason
import qualified Parun.Codec.Facing as Codec.Facing
import qualified Parun.Codec.GameEvent as Codec.GameEvent
import qualified Parun.Codec.GrantedAbility as Codec.GrantedAbility
import qualified Parun.Codec.Keyword as Codec.Keyword
import qualified Parun.Codec.ManaCost as Codec.ManaCost
import qualified Parun.Codec.ManaSymbol as Codec.ManaSymbol
import qualified Parun.Codec.ManaType as Codec.ManaType
import qualified Parun.Codec.Measure as Codec.Measure
import qualified Parun.Codec.PlanarDieFace as Codec.PlanarDieFace
import qualified Parun.Codec.Reply as Codec.Reply
import qualified Parun.Codec.SoleDesignation as Codec.SoleDesignation
import qualified Parun.Codec.StoredResult as Codec.StoredResult
import qualified Parun.Codec.Subtype as Codec.Subtype
import qualified Parun.Codec.TextWord as Codec.TextWord
import qualified Parun.Codec.WordFamily as Codec.WordFamily
import qualified Parun.Codec.Zone as Codec.Zone
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.TextWord as TextWord.Engine
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Oracle.Cost as Oracle.Cost
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Target as Oracle.Target
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Play.Wording as Wording
import qualified Parun.Scenario.PromptOffer as PromptOffer
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.HybridPayment as HybridPayment
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.NewWord as NewWord
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.PhyrexianPayment as PhyrexianPayment
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Reply as R
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.StoredResult as StoredResult
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.Tracker as Tracker
import qualified Parun.Types.Zone as Zone
import qualified Text.Read as Read

textOf :: R.Reply -> Maybe Text.Text
textOf reply = case reply of
  R.Text t -> Just t
  _ -> Nothing

objectOf :: R.Reply -> Maybe ObjectId.ObjectId
objectOf reply = do
  t <- textOf reply
  digits <- Text.stripPrefix (Text.pack "$") t
  fmap ObjectId.MkObjectId (Read.readMaybe (Text.unpack digits) >>= Natural.toWord64)

-- | An object the offer spells @"$7"@, named as the view shows it.
objectName :: PlayerView.PlayerView -> R.Reply -> Text.Text
objectName view reply = maybe (Text.pack "something") (Wording.named view) (objectOf reply)

-- | An object an offer lists, told apart from others of its name.
listedName :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
listedName naming view reply = maybe (Text.pack "something") (Wording.choosable naming view) (objectOf reply)

-- | A seat a listed offer names by its bare id, or declining as None.
playerName :: Naming.Naming -> R.Reply -> Text.Text
playerName naming reply = case reply of
  R.Text x -> maybe x (Wording.player naming) (playerOf reply)
  _ -> Text.pack "None"

-- | The seat a bare id names, as a listed offer and a player recipient
-- (recipientPlayer) carry it.
playerOf :: R.Reply -> Maybe PlayerId.PlayerId
playerOf reply = case reply of
  R.Text x -> PlayerId.MkPlayerId <$> Read.readMaybe (Text.unpack x)
  _ -> Nothing

recipientName :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
recipientName naming view reply = case reply of
  R.Array [R.Text tag, R.Text x]
    | tag == Text.pack "Player" -> maybe x (Wording.player naming) (playerOf (R.Text x))
    | tag == Text.pack "CitysBlessing" -> maybe x (Wording.trackerName naming . Tracker.CitysBlessing) (playerOf (R.Text x))
    | tag == Text.pack "Designation" -> maybe x (Wording.trackerName naming . Tracker.Sole) (decoded Codec.SoleDesignation.codec (R.Text x))
    | otherwise -> listedName naming view (R.Text x)
  R.Array [R.Text tag, R.Null] | tag == Text.pack "DayAndNight" -> Wording.trackerName naming Tracker.DayAndNight
  _ -> Text.pack "something"

-- | CR 406.4's pile, named by its number in the offer's "piles", and as a
-- foretold card where it is one (CR 702.143e); a draw past the first out of it
-- is named by its ordinal.
pileName :: R.Reply -> R.Reply -> Text.Text
pileName offer draw =
  let pile = Protocol.field "pile" draw
      numbered = do
        entries <- Protocol.field "piles" offer >>= Protocol.arrayOf
        Maybe.listToMaybe (do R.Array [listed, n] <- entries; Monad.guard (Just listed == pile); Maybe.maybeToList (Protocol.naturalOf n))
      foretold = (pile >>= Protocol.field "type" >>= textOf) == Just (Text.pack "OfForetold")
      nth = maybe Text.empty (\n -> if n > 1 then Text.pack (", card " <> show n) else Text.empty) (Protocol.field "ordinal" draw >>= Protocol.naturalOf)
   in maybe (Text.pack "A face-down pile") (capitalised . Wording.faceDownPile) numbered <> (if foretold then Text.pack ", a foretold card" else Text.empty) <> nth

-- | CR 406.4: the number of the face-down exiled pile an option's objects are
-- all in, where the seat may look at none of them.
pileOffered :: PlayerView.PlayerView -> [R.Reply] -> Maybe Natural.Type.Natural
pileOffered view members = do
  objects <- traverse objectOf members >>= traverse (\oid -> Map.lookup oid (Wording.objects view))
  Monad.guard (Foldable.all (Maybe.isNothing . ObjectView.face) objects)
  case ListUtils.nubOrd (fmap ObjectView.faceDownPile objects) of
    [Just n] -> Just n
    _ -> Nothing

-- | What a shortcut's step says a player chose (Parun.Scenario.Chosen).
chosenName :: Maybe Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
chosenName naming view reply = case reply of
  R.Null -> Text.pack "nothing"
  R.Array [] -> Text.pack "nothing"
  R.Array [R.Text tag, pid] | tag == Text.pack "Player" -> maybe (Text.pack "a player") (\known -> playerName known pid) naming
  R.Array _ | Just mana <- decoded Codec.ManaCost.codec reply -> Wording.manaCost mana
  R.Array xs ->
    -- An ability's source alone, unless another's is the same.
    let sources = Maybe.mapMaybe (Protocol.field "source") xs
        brief x = case Protocol.field "source" x of
          Just source | source /= R.Null, Foldable.length (filter (== source) sources) == 1 -> source
          _ -> x
     in Text.intercalate (Text.pack ", ") (fmap (chosenName naming view . brief) xs)
  R.Object _
    -- An ability or replacement effect, by its source and Oracle text.
    | Just source <- Protocol.field "source" reply ->
        let quoted = foldMap (\t -> Text.pack "\x201c" <> t <> Text.pack "\x201d") (Protocol.field "text" reply >>= textOf)
         in Text.unwords (filter (not . Text.null) [if source == R.Null then Text.empty else chosenName naming view source, quoted])
    | Just to <- Protocol.field "to" reply,
      Just how <- Protocol.field "as" reply ->
        chosenName naming view to <> Text.pack " (" <> foldMap (\n -> Text.pack (show n <> " ")) (Protocol.field "amount" reply >>= Protocol.naturalOf) <> chosenName naming view how <> Text.pack ")"
    | Just name <- Protocol.field "name" reply >>= textOf -> name
    | Just to <- Protocol.field "to" reply,
      Just n <- Protocol.field "amount" reply >>= Protocol.naturalOf ->
        chosenName naming view to <> Text.pack (" (" <> show n <> ")")
  _
    | Maybe.isJust (objectOf reply) -> objectName view reply
    -- Oracle text closes its own sentence, which goes on here.
    | Just t <- textOf reply, Text.any (== ' ') t -> Maybe.fromMaybe t (Text.stripSuffix (Text.pack ".") t)
    | otherwise -> optionName (Maybe.fromMaybe Wording.unnamed naming) view reply

-- | A word an offer spells an option with: a yes or no as one
-- (Parun.Types.OptionalDecision), a subtype as printed, a tag joining words
-- (BuysBack) as words, and anything else, a card's name say, as itself.
tagName :: Text.Text -> Text.Text
tagName t
  | t == Text.pack "Exercises" = Text.pack "Yes"
  | t == Text.pack "Declines" = Text.pack "No"
  | Just subtype <- decoded Codec.Subtype.codec (R.Text t) = Subtype.subtypeWord subtype
  | Text.all (\c -> Char.isAsciiUpper c || Char.isAsciiLower c) t,
    Text.any Char.isAsciiUpper (Text.drop 1 t) =
      capitalised (Wording.spaced t)
  | otherwise = t

-- | A phrase with its first letter upper-case, to open a label.
capitalised :: Text.Text -> Text.Text
capitalised t = maybe t (\(c, rest) -> Text.cons (Char.toUpper c) rest) (Text.uncons t)

-- | 'optionName' of an offer of this kind: a ChooseWord's word, an artist's
-- name say, is no tag to read as words, but itself.
optionNameOf :: Text.Text -> Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
optionNameOf kind naming view reply = case reply of
  R.Text t | kind == Text.pack "ChooseWord" -> t
  _ -> optionName naming view reply

-- | An option of a listed offer: an object as listedName names it, a
-- recipient or attack target as recipientName does, declining as None, an
-- empty set (CR 700.3d's empty pile) as Nothing, a face-down exiled pile by its
-- number (pileOffered), and a word or number as itself.
optionName :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
optionName naming view reply = case reply of
  R.Null -> Text.pack "None"
  R.Array [] -> Text.pack "Nothing"
  R.Number n -> Text.pack (show n)
  R.Text t
    | Maybe.isJust (objectOf reply) -> listedName naming view reply
    | otherwise -> tagName t
  R.Array [R.Text tag, _] | Foldable.elem tag (fmap Text.pack ["Player", "Planeswalker", "Battle"]) -> recipientName naming view reply
  R.Array xs
    | Just n <- pileOffered view xs -> capitalised (Wording.faceDownPile n)
    | otherwise -> Text.intercalate (Text.pack ", ") (fmap (optionName naming view) xs)
  -- A damage event (Parun.Scenario.PromptOffer.damageEvent Protocol.namer).
  R.Object _
    | Just source <- Protocol.field "source" reply,
      Just target <- Protocol.field "target" reply,
      Just amount <- Protocol.field "amount" reply >>= Protocol.naturalOf ->
        Text.concat [objectName view source, Text.pack (" deals " <> show amount <> " damage to "), recipientName naming view target]
    -- What an earlier player answered a state-based action (CR 101.4b,
    -- Parun.Types.CheckAnswer).
    | Just kept <- Protocol.field "kept" reply -> Text.pack "keeps " <> objectName view kept
    | Just battle <- Protocol.field "battle" reply,
      Just protector <- Protocol.field "protector" reply ->
        Text.concat [playerName naming protector, Text.pack " to protect ", objectName view battle]
    | Just commander <- Protocol.field "commander" reply,
      Just decision <- Protocol.field "decision" reply ->
        objectName view commander <> Text.pack (if decision == R.Text (Text.pack "Returns") then " to the command zone" else " stays where it is")
    -- A counter's kind, a mana type, or another tagged value by its tag.
    | Just kind <- decoded (Codec.CounterKind.codec Codec.Keyword.codec) reply -> Wording.counterName kind <> Text.pack " counter"
    | Just mana <- decoded Codec.ManaType.codec reply -> Text.pack "{" <> Wording.manaType mana <> Text.pack "}"
    -- A keyword ability (Prompt.ChooseKeyword), as it is printed.
    | Just printed <- decoded Codec.Keyword.codec reply >>= Maybe.listToMaybe . Oracle.Keyword.printed (Text.pack "this creature") -> printed
    -- A permission to cast (Parun.Codec.CastFromZone) by where it opens: CR
    -- 400.11's outside the game, a zone, or both.
    | Just places <- permissionPlaces reply -> Text.pack "from " <> Text.intercalate (Text.pack " or ") places
    -- A facing a cast may take (CR 708.4).
    | Just (Facing.FaceDown state) <- decoded Codec.Facing.codec reply -> faceDownFor (FaceDownState.reason state)
    | Just tag <- Protocol.field "type" reply >>= textOf -> tagName tag <> foldMap (\value -> Text.pack " " <> optionName naming view value) (Protocol.field "value" reply)
    -- A cost, as Oracle text prints it.
    | Maybe.isJust (Protocol.field "components" reply) -> candidateName Text.empty reply
  _ -> plainName reply

-- | Where a permission to cast opens, outside the game first, as The
-- Holodeck's Oracle text orders them; Nothing for an offer that is no such
-- permission.
permissionPlaces :: R.Reply -> Maybe [Text.Text]
permissionPlaces reply =
  let outside = do
        Monad.guard (Protocol.field "outsideTheGame" reply == Just (R.Boolean True))
        [Text.pack "outside the game"]
      zone = do
        Just z <- [Protocol.field "from" reply >>= Protocol.field "zone" >>= textOf]
        pure (Text.pack "the " <> Text.toLower z)
   in if Foldable.null (outside <> zone) then Nothing else Just (outside <> zone)

-- | A ChooseCost candidate's cost as Oracle text prints it (Oracle.Cost.cost),
-- or the offer itself where it does not print.
candidateName :: Text.Text -> R.Reply -> Text.Text
candidateName self candidate =
  let -- Its mana and each component apart, where the whole does not print.
      piecewise =
        let mana = do
              Just m <- [Protocol.field "mana" candidate >>= decoded Codec.ManaCost.codec]
              Monad.guard (not (Foldable.null (ManaCost.unwrap m)))
              pure (Wording.manaCost m)
            -- CostComponent.OneInstruction groups parts and InsteadOfMana
            -- licenses what the candidates taking it name: neither is a payment.
            unpaid component = Foldable.elem (Protocol.field "type" component >>= textOf) (fmap (Just . Text.pack) ["OneInstruction", "InsteadOfMana"])
            components = foldMap (fmap (componentName self) . filter (not . unpaid)) (Protocol.field "components" candidate >>= Protocol.arrayOf)
         in if Foldable.null (mana <> components) then plainName candidate else Text.intercalate (Text.pack ", ") (mana <> components)
   in Maybe.fromMaybe piecewise (decoded (Codec.Cost.codec Codec.Keyword.codec) candidate >>= Maybe.listToMaybe . Oracle.Cost.cost self (Oracle.Keyword.keywordWord self))

-- | A cost component as Oracle text prints it (Oracle.Cost.component), or in
-- plain words where it does not print.
componentName :: Text.Text -> R.Reply -> Text.Text
componentName self component = case component of
  -- One instruction written as several components (CostComponent.OneInstruction).
  R.Array parts -> Text.intercalate (Text.pack " and ") (fmap (componentName self) parts)
  _ -> Maybe.fromMaybe (plainName component) (decoded (Codec.CostComponent.codec Codec.Keyword.codec) component >>= Maybe.listToMaybe . Oracle.Cost.component self (Oracle.Keyword.keywordWord self))

-- | A value an offer spells that nothing renders, in words rather than JSON:
-- each tag spaced, a fixed amount as its number, and an empty filter as
-- nothing.
plainName :: R.Reply -> Text.Text
plainName reply =
  let go r = case r of
        R.Null -> []
        R.Boolean _ -> []
        R.Number n -> [Text.pack (show n)]
        R.Text t -> [Text.toLower (Wording.spaced t)]
        R.Array xs -> Foldable.concatMap go xs
        R.Object pairs
          | Just (R.Text tag) <- lookup (Text.pack "type") pairs ->
              (Monad.guard (Foldable.notElem tag (fmap Text.pack ["Fixed", "And", "Literal", "Exactly"])) *> [Text.toLower (Wording.spaced tag)])
                <> foldMap go (lookup (Text.pack "value") pairs)
          | otherwise -> Foldable.concatMap (go . snd) pairs
   in Text.unwords (filter (not . Text.null) (go reply))

decoded :: Codec.Codec a -> R.Reply -> Maybe a
decoded codec = either (const Nothing) Just . Codec.decode codec . Codec.Reply.toValue

-- | An action as the offer names it. A naming addresses it to the view's
-- seat, naming the owner of a zone a card is played from (`playedFrom`);
-- without one, no owner is named.
actionName :: Maybe Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
actionName naming view action =
  let object = fmap (objectName view) (Protocol.field "object" action)
      subject = Maybe.fromMaybe Text.empty (actionSubject view action)
      from = playedFrom naming view action
   in case maybe "" Text.unpack (Protocol.field "action" action >>= textOf) of
        "Pass" -> Text.pack "Pass"
        "PlayLand" -> Text.pack "Play " <> subject <> from
        "Cast" -> Text.pack "Cast " <> subject <> from <> castFacing action
        -- CR 201.4: as a card still to be named, and what allows it.
        "CastAsAnother" -> Text.pack "Cast " <> subject <> from <> Text.pack " as another card" <> foldMap (\src -> Text.pack " (" <> objectName view src <> Text.pack ")") (Protocol.field "under" action)
        -- The ability's Oracle text where the offer carries it, which says
        -- what it costs and does.
        "Activate"
          | Just text <- Protocol.field "text" action >>= textOf -> subject <> Text.pack ": " <> text
          | otherwise -> maybe (Text.pack "Activate an ability of ") (\i -> Text.pack ("Activate ability " <> show (i + 1) <> " of ")) (Protocol.field "ability" action >>= Protocol.naturalOf) <> subject
        "ActivateManaAbility" -> Text.pack "Activate a mana ability of " <> subject
        -- CR 701.40c: which procedure, where two may turn one permanent up.
        "TurnFaceUp" -> Text.pack "Turn face up " <> subject <> foldMap (\p -> Text.pack " (" <> Wording.spaced p <> Text.pack ")") (Protocol.field "procedure" action >>= textOf)
        -- CR 116.2d: which of the permanent's abilities is ignored.
        "Ignore" -> Text.pack "Ignore " <> subject <> foldMap (Text.pack "'s " <>) (Protocol.field "abilityName" action >>= textOf)
        -- CR 702.170a: which plot cost is paid.
        "Plot" -> Text.pack "Plot " <> subject <> from <> foldMap (\c -> Text.pack " for " <> candidateName subject c) (Protocol.field "cost" action)
        kind -> capitalised (Wording.spaced (Text.pack kind)) <> maybe Text.empty (Text.pack " " <>) object

-- | Where an action's card is played, cast or plotted from, where the view
-- shows it anywhere but the hand of the view's seat: " from exile", " from
-- your graveyard", " from the command zone". Nothing for a card the view
-- cannot place, hidden or outside the game.
playedFrom :: Maybe Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
playedFrom naming view action = case Protocol.field "object" action >>= objectOf >>= Wording.located view of
  Just (Zone.Hand, o) | Just (ObjectView.owner o) == PlayerView.viewer view -> Text.empty
  Just (z, o) ->
    Text.pack " from "
      <> maybe (PromptOffer.zoneName z) (\n -> Wording.ownedZone n (PlayerView.viewer view) (Just (ObjectView.owner o)) z) naming
  Nothing -> Text.empty

-- | A face-down cast's facing (CR 708.4) and the keyword it uses: " face
-- down (morph)", " face down (disguise)"; a bare " face down" where no
-- keyword allows it (Illusionary Mask); nothing for a face-up cast.
castFacing :: R.Reply -> Text.Text
castFacing action = case Protocol.field "faceDown" action of
  Nothing -> Text.empty
  Just reason -> foldMap (Text.cons ' ' . faceDownFor) (decoded Codec.FaceDownReason.codec reason)

-- | Being cast face down, and the keyword that allows it.
faceDownFor :: FaceDownReason.FaceDownReason -> Text.Text
faceDownFor reason = Text.pack "face down" <> foldMap (\k -> Text.pack (" (" <> k <> ")")) (castKeyword reason)

-- | The keyword a face-down cast announces: CR 702.37c's morph, megamorph's
-- too (CR 702.37b), and CR 702.168b's disguise.
castKeyword :: FaceDownReason.FaceDownReason -> Maybe String
castKeyword reason = case reason of
  FaceDownReason.Morphed -> Just "morph"
  FaceDownReason.Disguised -> Just "disguise"
  FaceDownReason.Manifested -> Nothing
  FaceDownReason.Cloaked -> Nothing
  FaceDownReason.TurnedFaceDown -> Nothing
  FaceDownReason.EnteredFaceDown -> Nothing
  FaceDownReason.CastFaceDown -> Nothing
  FaceDownReason.HiddenAgenda -> Nothing
  FaceDownReason.SecretCommander -> Nothing

-- | An action as a verb phrase within a sentence: the label's own case bar
-- its first letter, and an activation by its source alone.
actionPhrase :: Maybe Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
actionPhrase naming view action
  | (Protocol.field "action" action >>= textOf) == Just (Text.pack "Activate") = Text.pack "activate " <> Maybe.fromMaybe Text.empty (actionSubject view action)
  | otherwise = maybe Text.empty (\(c, rest) -> Text.cons (Char.toLower c) rest) (Text.uncons (actionName naming view action))

-- | What an action acts on: the name the offer gives, else its object's.
actionSubject :: PlayerView.PlayerView -> R.Reply -> Maybe Text.Text
actionSubject view action = Monad.mplus (Protocol.field "name" action >>= textOf) (fmap (objectName view) (Protocol.field "object" action))

-- | A list's options as shown, each beside its index in the list: an option
-- is dropped when an earlier one plays, casts or plots a card in the seat's
-- hand that the view shows exactly as it shows this one's, bar its id, and
-- the two offers match bar the object. Other actions never merge, and neither
-- do cards elsewhere, which a permission may tell apart.
distinct :: PlayerView.PlayerView -> [R.Reply] -> [(Integer, R.Reply)]
distinct view =
  let keep (keys, kept) (i, option) = case key option of
        Just k | Foldable.elem k keys -> (keys, kept)
        k -> (maybe keys (: keys) k, (i, option) : kept)
      held =
        Map.fromList
          ( do
              s <- PlayerView.seats view
              Monad.guard (Just (SeatView.player s) == PlayerView.viewer view)
              o <- SeatView.hand s
              pure (ObjectView.object o, o)
          )
      key option = do
        kind <- Protocol.field "action" option >>= textOf
        Monad.guard (Foldable.elem kind (fmap Text.pack ["PlayLand", "Cast", "Plot"]))
        o <- Protocol.field "object" option >>= objectOf >>= (\x -> Map.lookup x held)
        pairs <- case option of
          R.Object pairs -> Just pairs
          _ -> Nothing
        pure (filter ((/= Text.pack "object") . fst) pairs, o {ObjectView.object = ObjectId.MkObjectId 0})
   in reverse . snd . Foldable.foldl' keep ([], []) . zip [0 ..]

-- | Recipients grouped by seat, the deciding seat's first, each seat's
-- player ahead of its objects, and otherwise in the offer's order.
bySeat :: PlayerView.PlayerView -> [R.Reply] -> [R.Reply]
bySeat view =
  let key reply =
        let pid = maybe (recipientPlayer reply) (Wording.seatOf view) (recipientObject reply)
         in (Maybe.isNothing pid, fmap (\p -> (Just p /= PlayerView.viewer view, p)) pid, Maybe.isJust (recipientObject reply))
   in List.sortOn key

-- | The player a recipient names, if it is one.
recipientPlayer :: R.Reply -> Maybe PlayerId.PlayerId
recipientPlayer reply = case reply of
  R.Array [R.Text tag, x] | tag == Text.pack "Player" -> playerOf x
  _ -> Nothing

-- | The object a recipient names, if it is neither a player nor a tracker.
recipientObject :: R.Reply -> Maybe ObjectId.ObjectId
recipientObject reply = case reply of
  R.Array [R.Text tag, x] | Foldable.notElem tag (fmap Text.pack ["Player", "Designation", "CitysBlessing", "DayAndNight"]) -> objectOf x
  _ -> Nothing

-- | The object an option names, bare or as a recipient.
objectNamed :: R.Reply -> Maybe ObjectId.ObjectId
objectNamed option = Monad.mplus (objectOf option) (recipientObject option)

-- | The object an entry stands for (entryName): the one stating it (CR 616.1),
-- or the one its action is of.
entryObject :: R.Reply -> Maybe ObjectId.ObjectId
entryObject entry = Foldable.asum (fmap (\key -> Protocol.field key entry >>= objectOf) ["source", "object"])

-- | A mana source a payment offers, and the mana each of its abilities makes.
manaSource :: R.Reply -> Maybe (R.Reply, [[ManaType.ManaType]])
manaSource reply = do
  source <- Protocol.field "source" reply
  makes <- Protocol.field "makes" reply >>= decoded (Common.list (Common.list Codec.ManaType.codec))
  pure (source, makes)

-- | Where Pass sits in a ChooseAction offer whose every other action is a
-- mana ability (CR 605.3a), or has every player pass (CR 733.2a), which a
-- client need not ask about.
onlyPass :: R.Reply -> Maybe Integer
onlyPass offer = do
  kinds <- Protocol.arrayOf offer >>= traverse (Protocol.field "action" >=> textOf)
  Monad.guard (Foldable.all (\x -> Foldable.elem x [Text.pack "Pass", Text.pack "ActivateManaAbility", Text.pack "PassAhead"]) kinds)
  fmap toInteger (List.elemIndex (Text.pack "Pass") kinds)

-- | CR 601.2g: the next source auto taps, and the colors it is tapped for (none
-- for generic mana). The payer's pool goes first against the cost; then each
-- colored symbol still owed is paid from the source that makes the fewest of
-- the colors still owed, then generic mana from the source that makes the
-- fewest types. A source the ability being paid for must tap is never chosen
-- (claimedBy), one the spell or ability targets goes last (aimedAt), then a tie
-- goes to the source tapping gives up least (forgone). Nothing when the cost
-- holds a symbol other than generic or one type of mana, when the pool already
-- covers it, or when no source makes what is still owed.
autoSource :: PlayerView.PlayerView -> R.Reply -> Maybe (R.Reply, Set.Set ManaType.ManaType)
autoSource view offer = do
  (colored, generic) <- owing view offer
  offered <- Protocol.field "sources" offer >>= Protocol.arrayOf >>= traverse manaSource
  let sources = filter (\(source, _) -> maybe True (\x -> Set.notMember x (claimedBy view)) (objectOf source)) offered
      wanted = Set.fromList colored
      makes (_, yields) = Set.fromList (Foldable.concat yields)
      fewest by = Maybe.listToMaybe . List.sortOn by
      aimed (source, _) = maybe False (\x -> Set.member x (aimedAt view)) (objectOf source)
  source <-
    if not (Set.null wanted)
      then fewest (\s -> (Set.size (Set.intersection wanted (makes s)), Set.size (makes s), aimed s, forgone view (fst s))) (filter (not . Set.disjoint wanted . makes) sources)
      else
        if generic > 0
          then fewest (\s -> (Set.size (makes s), aimed s, forgone view (fst s))) (filter (not . Set.null . makes) sources)
          else Nothing
  pure (fst source, Set.intersection wanted (makes source))

-- | CR 601.2c / 602.2b: the objects the top of the stack targets, which is
-- what a payment pays for as it is cast or activated (CR 601.2a). Tapping
-- one of them may spend what the spell is about to give it (Overgrowth).
aimedAt :: PlayerView.PlayerView -> Set.Set ObjectId.ObjectId
aimedAt view = Set.fromList (foldMap (Maybe.mapMaybe Recipient.objectOf . ObjectView.targets) (Maybe.listToMaybe (PlayerView.stack view)))

-- | CR 601.2g-h / 107.5: the source of the ability on top of the stack where
-- its cost holds {T}. Mana abilities come before costs, so tapping that source
-- for mana leaves its {T} unpayable. Other components naming the source
-- ({Q}, exert, sacrifice, return, move) can still be paid once it is tapped.
claimedBy :: PlayerView.PlayerView -> Set.Set ObjectId.ObjectId
claimedBy view = Set.fromList $ do
  top <- Maybe.maybeToList (Maybe.listToMaybe (PlayerView.stack view))
  AbilityView.MkAbilityView (Just source) _ (Just (StackedAbility.Activated ability)) <- Maybe.maybeToList (ObjectView.ability top)
  Monad.guard (Foldable.elem CostComponent.TapThis (Cost.components (ActivatedAbility.cost ability)))
  pure source

-- | What tapping a mana source gives up, least first: whether it is a
-- creature, which could otherwise attack or block, whether it is not a land,
-- and how many of its activated abilities are not mana abilities (CR 605.1a).
-- A source the view does not show gives up nothing it can tell.
forgone :: PlayerView.PlayerView -> R.Reply -> (Bool, Bool, Int)
forgone view source = case objectOf source >>= (\x -> Map.lookup x (Wording.objects view)) of
  Nothing -> (False, False, 0)
  Just o ->
    ( Wording.isA CardType.Creature o,
      not (Wording.isA CardType.Land o),
      maybe 0 (Foldable.length . filter (not . ManaAbility.isManaAbility) . ProjectedCharacteristics.activatedAbilities) (ObjectView.characteristics o)
    )

-- | CR 601.2g-h: what of a ChooseManaSource offer's cost the payer's pool leaves
-- owed: each colored symbol the pool cannot pay, the generic mana the rest of
-- the pool does not cover. Nothing when the cost holds a symbol other than
-- generic or one type of mana.
owing :: PlayerView.PlayerView -> R.Reply -> Maybe ([ManaType.ManaType], Natural.Type.Natural)
owing view offer =
  let owedOf symbol = case symbol of
        ManaSymbol.Generic n -> Just (Left n)
        ManaSymbol.OfType t -> Just (Right t)
        _ -> Nothing
      spendOne (still, pool) t = case List.elemIndex t pool of
        Just i -> (still, take i pool <> drop (i + 1) pool)
        Nothing -> (still <> [t], pool)
   in do
        cost <- Protocol.field "cost" offer >>= decoded Codec.ManaCost.codec
        owed <- traverse owedOf (ManaCost.unwrap cost)
        let pool = foldMap (fmap ManaUnit.manaType . Mana.unwrap . SeatView.manaPool) (payerSeat view offer)
            (colored, unspent) = Foldable.foldl' spendOne ([], pool) (Either.rights owed)
            generic = Foldable.sum (Either.lefts owed)
        pure (colored, generic - min generic (Natural.length unspent))

-- | CR 601.2b: the half of a hybrid symbol auto announces, given the source
-- question it last answered: one that payment does not still owe (owing),
-- leaving the mana it needs to pay it, else the first offered.
hybridHalf :: PlayerView.PlayerView -> Maybe R.Reply -> R.Reply -> Maybe R.Reply
hybridHalf view outer offer = do
  halves <- Protocol.field "options" offer >>= Protocol.arrayOf
  let owed = foldMap fst (outer >>= owing view)
      spared half = maybe False (\t -> Foldable.notElem t owed) (decoded Codec.ManaType.codec half)
  Monad.mplus (Foldable.find spared halves) (Maybe.listToMaybe halves)

-- | CR 605.1b: the type auto chooses for mana a triggered mana ability adds as
-- auto taps a source (Verdant Haven), given the source question it last
-- answered: the first offered that payment still owes (owing), else the
-- first offered.
owedType :: PlayerView.PlayerView -> R.Reply -> R.Reply -> Maybe R.Reply
owedType view outer offer = do
  types <- Protocol.field "options" offer >>= Protocol.arrayOf
  let owed = foldMap fst (owing view outer)
      owes t = maybe False (\x -> Foldable.elem x owed) (decoded Codec.ManaType.codec t)
  Monad.mplus (Foldable.find owes types) (Maybe.listToMaybe types)

-- | CR 601.2b: the route auto announces for a monocolored hybrid symbol (CR
-- 107.4e) or a Phyrexian one (CR 107.4f): its one mana, which the engine
-- offers only where the rest of the cost stays payable
-- (Parun.Engine.Mana.announce), so two mana or 2 life only when no mana route
-- is left.
manaRoute :: R.Reply -> Maybe R.Reply
manaRoute offer = do
  routes <- Protocol.field "options" offer >>= Protocol.arrayOf
  let cheap = fmap (R.Text . Text.pack) [show HybridPayment.PaysTyped, show PhyrexianPayment.PaysMana]
  Monad.mplus (Foldable.find (\r -> Foldable.elem r cheap) routes) (Maybe.listToMaybe routes)

-- | The seat of a payment offer's payer.
payerSeat :: PlayerView.PlayerView -> R.Reply -> Maybe SeatView.SeatView
payerSeat view offer = do
  payer <- Protocol.field "payer" offer >>= textOf >>= Read.readMaybe . Text.unpack
  Foldable.find ((== PlayerId.MkPlayerId payer) . SeatView.player) (PlayerView.seats view)

-- | A recipient as a target prompt lists it: as recipientName names it, and a
-- pile as pileName does.
targetName :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> R.Reply -> Text.Text
targetName naming view offer reply =
  let -- A player by their life total too, which aiming damage weighs.
      life = case reply of
        _
          | Just pid <- recipientPlayer reply,
            seat : _ <- filter ((== pid) . SeatView.player) (PlayerView.seats view) ->
              Text.pack (" (" <> show (SeatView.life seat) <> " life)")
        _ -> Text.empty
   in case reply of
        R.Array [R.Text tag, draw] | tag == Text.pack "Pile" -> pileName offer draw
        _ -> recipientName naming view reply <> life

-- | A ChooseTargets offer's source and its slots: name, how many, and the
-- legal recipients.
slotsOf :: Question.Question -> Maybe (R.Reply, [(R.Reply, Natural.Type.Natural, [R.Reply])])
slotsOf question = do
  let offer = Question.offer question
  source <- Protocol.field "source" offer
  slots <- Protocol.field "slots" offer >>= Protocol.arrayOf
  parsed <- Traversable.for slots $ \slot -> case slot of
    R.Array [name, R.Array [wanted, R.Array legal]] -> fmap (\n -> (name, n, legal)) (Protocol.naturalOf wanted)
    _ -> Nothing
  pure (source, parsed)

-- | A trigger ordering's entry: its source, and its Oracle text where the
-- offer carries it.
triggerName :: PlayerView.PlayerView -> R.Reply -> Text.Text
triggerName = sourcedName (Text.pack "'s triggered ability")

-- | An entry naming its source (null for none, a rule's), and after it its
-- Oracle text where the offer carries it, or `noun` where it does not; a
-- hand action's place among its card's where the offer says it.
sourcedName :: Text.Text -> PlayerView.PlayerView -> R.Reply -> Text.Text
sourcedName noun view entry =
  let source = maybe (Text.pack "A rule") (objectName view) (Monad.mfilter (/= R.Null) (Protocol.field "source" entry))
      place = foldMap (\i -> Text.pack (" (ability " <> show (i + 1) <> ")")) (Protocol.field "ability" entry >>= Protocol.naturalOf)
   in maybe (source <> noun) (\text -> source <> Text.pack ": " <> text) (Protocol.field "text" entry >>= textOf) <> place

-- | A unit of mana in the pool: its type, and what sets it apart from others
-- of its type (CR 106.6, 106.4, 107.4h).
unitName :: ManaUnit.ManaUnit -> Text.Text
unitName unit =
  let notes =
        ( do
            ProductionTag.Supertype st <- Set.toList (ManaUnit.tags unit)
            pure (Text.pack "from a " <> Oracle.Filter.supertype st <> Text.pack " source")
        )
          <> ( do
                 ProductionTag.Subtype st <- Set.toList (ManaUnit.tags unit)
                 pure (Text.pack "from a " <> Subtype.subtypeWord st)
             )
          <> ( do
                 ProductionTag.CardType ct <- Set.toList (ManaUnit.tags unit)
                 pure (Text.pack "from " <> article (Oracle.Filter.cardType Oracle.Filter.Singular ct))
             )
          <> (Monad.guard (Set.member ProductionTag.Rainbow (ManaUnit.tags unit)) *> [Text.pack "from a source of two or more colors"])
          <> (Monad.guard (Set.member ProductionTag.CostLife (ManaUnit.tags unit)) *> [Text.pack "that cost you life"])
          <> ( do
                 Monad.guard (ManaUnit.retention unit == ManaRetention.UntilEndOfTurn)
                 [Text.pack "kept until end of turn"]
             )
          <> ( do
                 Monad.guard (ManaUnit.retention unit == ManaRetention.UntilEndOfCombat)
                 [Text.pack "kept until end of combat"]
             )
          <> ( do
                 Monad.guard (not (Set.null (ManaUnit.restrictions unit)))
                 [Text.pack "restricted"]
             )
          <> (Monad.guard (Maybe.isJust (ManaUnit.rider unit) || Maybe.isJust (ManaUnit.spendTrigger unit)) *> [Text.pack "with an effect when spent"])
      article noun = (if Foldable.elem (Text.take 1 noun) (fmap Text.singleton ("aeiou" :: String)) then Text.pack "an " else Text.pack "a ") <> noun
   in Text.pack "{" <> Wording.manaType (ManaUnit.manaType unit) <> Text.pack "}" <> (if Foldable.null notes then Text.empty else Text.pack " (" <> Text.intercalate (Text.pack ", ") notes <> Text.pack ")")

-- | A mana source as an offer names it, beside the mana types of each yield.

-- | What the first item of an order is, by the prompt's kind and what its
-- offer tells.
orderNote :: Text.Text -> R.Reply -> Text.Text
orderNote kind offer = case Text.unpack kind of
  -- CR 401.4: from the top inward.
  "ArrangeLibraryCards" -> Text.pack "the first goes on top"
  "ArrangeLibraryArrivals" -> case Protocol.field "end" offer of
    Just (R.Text end) | end == Text.pack "Top" -> Text.pack "the first goes on top"
    _ -> Text.pack "the first goes on the bottom"
  -- CR 613.7m.
  "OrderTimestamps" -> Text.pack "the first gets the earliest timestamp"
  "OrderActivations" -> Text.pack "the first is activated first"
  "OrderEntries" -> Text.pack "the first applies its as-enters effects first"
  "OrderCostComponents" -> Text.pack "the first is paid first"
  -- CR 713.8a.
  "OrderComponentCards" -> Text.pack "the first goes into " <> maybe (Text.pack "the zone") PromptOffer.zoneName (Protocol.field "zone" offer >>= decoded Codec.Zone.codec) <> Text.pack " first"
  _ -> Text.pack "the first goes first"

-- | An entry of an offer naming what each option picks
-- (Parun.Scenario.PromptOffer.indexing): a cast as actionName names it, an
-- entering shape as PromptOffer.shapeName does, an event as the log tells it, an
-- object stating something as sourcedName names it, a roll modifier as
-- modifierName does, a die adjustment by its way, die and amount, a number put
-- in place of a die's result by both, an unwitnessed event (null) as unseen, a
-- stored effect by its source and what it applies to, and anything else as an
-- option is named.
entryName :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
entryName naming view entry
  | Maybe.isJust (Protocol.field "action" entry) = actionName (Just naming) view entry
  | Just place <- Protocol.field "place" entry = modifierName naming view entry place
  | Just way <- Protocol.field "adjustment" entry >>= textOf,
    Just result <- Protocol.field "result" entry =
      way <> Text.pack " the die showing " <> landedName result <> foldMap (\amount -> Text.pack (" by " <> show amount)) (Protocol.field "amount" entry >>= Protocol.naturalOf)
  | Just number <- Protocol.field "number" entry,
    Just result <- Protocol.field "result" entry =
      case Protocol.field "of" entry >>= decoded Codec.Measure.codec of
        Just measure -> Text.pack "Exchange the die showing " <> landedName result <> Text.pack " with " <> Text.concat (take 1 (Oracle.Target.measure measure)) <> Text.pack " " <> landedName number
        Nothing -> Text.pack "Use the stored " <> landedName number <> Text.pack " for the die showing " <> landedName result
  | Just measure <- Protocol.field "measure" entry >>= decoded Codec.Measure.codec =
      Text.concat (take 1 (Oracle.Target.measure measure)) <> foldMap (\amount -> Text.pack (" (" <> show amount <> ")")) (Protocol.field "amount" entry >>= Protocol.naturalOf)
  -- A shape may leave out any of its fields, so any object reads as one that
  -- states nothing.
  | Just shape <- fmap PromptOffer.shapeName (decoded (Codec.EntryOption.codec (Codec.GrantedAbility.codec Codec.Card.codec)) entry),
    not (Text.null shape) =
      shape
  | Just event <- decoded Codec.GameEvent.codec entry =
      Maybe.fromMaybe (Common.render (Codec.Reply.toValue entry)) (Wording.event naming Nothing view (LoggedEvent.logged (EventGroup.MkEventGroup 0) event))
  | Just reached <- Protocol.field "appliesTo" entry >>= Protocol.arrayOf =
      let source = Maybe.fromMaybe (foldMap (objectName view) (Protocol.field "source" entry)) (Protocol.field "name" entry >>= textOf)
       in source <> (if Foldable.null reached then Text.empty else Text.pack ", on " <> Text.intercalate (Text.pack " and ") (fmap (\x -> if Maybe.isJust (objectOf x) then listedName naming view x else playerName naming x) reached))
  | Maybe.isJust (Protocol.field "source" entry) = sourcedName Text.empty view entry
  | entry == R.Null = Text.pack "Something you did not see"
  | otherwise = optionName naming view entry

-- | One throw as an offer spells it: a die's number, the planar die's face (CR
-- 901.3a) as the log tells it, or a coin's face.
landedName :: R.Reply -> Text.Text
landedName result = case decoded Codec.PlanarDieFace.codec result of
  Just face -> Wording.planarFace face
  Nothing -> Text.toLower (plainName result)

-- | CR 706.2b: a roll modifier (Prompt.ChooseRollModifier's entry) by the
-- object stating it, told apart from others of its name, and the die it
-- reaches by its place in the roll, counted from 1, and what it shows;
-- the whole roll where it names no die.
modifierName :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> R.Reply -> Text.Text
modifierName naming view entry place =
  let source = maybe (Text.pack "A rule") (listedName naming view) (Monad.mfilter (/= R.Null) (Protocol.field "source" entry))
      reach = case (Protocol.naturalOf place, Monad.mfilter (/= R.Null) (Protocol.field "result" entry)) of
        (Just at, Just result) -> Text.pack ("die " <> show (at + 1) <> ", showing ") <> landedName result
        _ -> Text.pack "the whole roll"
   in source <> Text.pack ": " <> reach

-- | CR 706.2a: a reroll's question (Prompt.Rethrow's offer): the die by its
-- place in the roll, counted from 1, and what it shows, the roll's every
-- result where it has more than one, and the cost where there is one. A
-- coin's (CR 705.1, Goblin Bookie's reflip) is worded as a reflip, beside
-- every coin its flipper flipped at once.
rerollQuestion :: Naming.Naming -> PlayerView.PlayerView -> Text.Text -> R.Reply -> Maybe Text.Text
rerollQuestion naming view self offer = do
  let face = Protocol.field "face" offer
      (verb, thing, whole) = if Maybe.isJust face then ("Reflip", "coin", "The coins") else ("Reroll", "die", "The roll")
  shown <- fmap landedName (Monad.mplus (Protocol.field "result" offer) face)
  results <- Protocol.field "results" offer >>= Protocol.arrayOf
  place <- Protocol.field "place" offer >>= Protocol.naturalOf
  let which
        | Foldable.length results > 1 = Text.pack (verb <> " " <> thing <> " " <> show (place + 1) <> " of " <> show (Foldable.length results) <> ", showing ") <> shown <> Text.pack ("? " <> whole <> ": ") <> Text.intercalate (Text.pack ", ") (withMembers naming view offer (fmap landedName results)) <> Text.pack "."
        | otherwise = Text.pack (verb <> " the " <> thing <> " showing ") <> shown <> Text.pack "?"
  pure (which <> foldMap (\cost -> Text.pack " Cost: " <> candidateName self cost <> Text.pack ".") (Protocol.field "cost" offer))

-- | CR 608.2f: which of the flips made at once Prompt.ChooseCoinResult keeps a
-- coin of, counted from 1, and what every one came up; empty for one alone.
flipsNote :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
flipsNote naming view offer = Maybe.fromMaybe Text.empty $ do
  flips <- Protocol.field "flips" offer >>= Protocol.arrayOf
  place <- Protocol.field "place" offer >>= Protocol.naturalOf
  let faces = Text.intercalate (Text.pack " and ") . fmap (Text.toLower . plainName) . Foldable.concat . Protocol.arrayOf
  pure (Text.pack (" Flip " <> show (place + 1) <> " of " <> show (Foldable.length flips) <> ". The flips: ") <> Text.intercalate (Text.pack ", ") (withMembers naming view offer (fmap faces flips)) <> Text.pack ".")

-- | CR 608.2d: each throw an offer lists, with the object or player it is for
-- in parentheses where the offer's "members" name one.
withMembers :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> [Text.Text] -> [Text.Text]
withMembers naming view offer throws =
  let for' member = if member == R.Null then Text.empty else Text.pack " (" <> memberName naming view member <> Text.pack ")"
   in zipWith (<>) throws (foldMap (fmap for') (Protocol.field "members" offer >>= Protocol.arrayOf) <> repeat Text.empty)

-- | A recipient named inside a sentence.
memberName :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
memberName naming view member =
  let name = recipientName naming view member
   in maybe name (Text.pack "your " <>) (Text.stripPrefix (Text.pack "Your ") name)

-- | CR 608.2d: a line for the object or player an offer's one throw, payment or
-- branch is for (its "member").
memberNotes :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> [Text.Text]
memberNotes naming view offer = foldMap (\member -> [Text.pack "For " <> memberName naming view member <> Text.pack "."]) (Protocol.field "member" offer)

-- | CR 608.2d: what a Prompt.ChooseRerolledDie option throws again: a Die
-- creature, one of the `throws` further out by its thrower and what it shows
-- (its place too where several were thrown), or none for the one under way.
rerolledName :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> R.Reply -> Text.Text
rerolledName naming view offer option =
  let furtherOut = do
        numbers <- Protocol.arrayOf option >>= traverse Protocol.naturalOf
        (index, place) <- case numbers of
          [index, place] -> Just (index, place)
          _ -> Nothing
        throws <- Protocol.field "throws" offer >>= Protocol.arrayOf
        throw <- Maybe.listToMaybe (List.genericDrop index throws)
        seat <- Protocol.field "thrower" throw >>= textOf >>= Read.readMaybe . Text.unpack
        results <- Protocol.field "results" throw >>= Protocol.arrayOf
        result <- Maybe.listToMaybe (List.genericDrop place (withMembers naming view throw (fmap landedName results)))
        let which = if Foldable.length results > 1 then Text.pack (" (" <> show (place + 1) <> " of " <> show (Foldable.length results) <> ")") else Text.empty
        pure (Text.pack "An earlier throw by " <> Wording.player naming (PlayerId.MkPlayerId seat) <> which <> Text.pack ", showing " <> result)
   in if option == R.Null then Text.pack "The one just thrown" else Maybe.fromMaybe (optionName naming view option) furtherOut

-- | CR 608.2f: a line for each throw made at the same time as the one a
-- question is over, by its thrower and what it shows.
besideNotes :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> [Text.Text]
besideNotes naming view offer = do
  throws <- foldMap pure (Protocol.field "beside" offer >>= Protocol.arrayOf)
  throw <- throws
  Just seat <- [Protocol.field "thrower" throw >>= textOf >>= Read.readMaybe . Text.unpack]
  Just results <- [Protocol.field "results" throw >>= Protocol.arrayOf]
  pure (Text.pack "Thrown at the same time by " <> Wording.player naming (PlayerId.MkPlayerId seat) <> Text.pack ": " <> Text.intercalate (Text.pack ", ") (withMembers naming view throw (fmap landedName results)) <> Text.pack ".")

-- | CR 706.4: a result Prompt.ChooseDieResult offers, beside what its
-- `carries` entry tells: who threw it, where another player did, each
-- natural result and event it carries, an unwitnessed one as unseen, and the
-- places of the roll's rerolls it carries.
resultName :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> R.Reply -> Text.Text
resultName naming view result carry =
  let seat = fmap PlayerId.MkPlayerId (Protocol.field "thrower" carry >>= textOf >>= Read.readMaybe . Text.unpack)
      thrower = do
        Just pid <- [seat]
        Monad.guard (Just pid /= PlayerView.viewer view)
        pure (Text.pack "thrown by " <> Wording.player naming pid)
      who pid = if Just pid == PlayerView.viewer view then Text.pack "you" else Wording.player naming pid
      event reply
        | reply == R.Null = Text.pack "something you did not see"
        | Just (GameEvent.DieResultSettled r) <- decoded Codec.GameEvent.codec reply,
          DieResult.reading r == RollReading.NaturalResult =
            who (DieResult.roller r) <> Text.pack (" rolled " <> show (DieResult.result r))
        | otherwise = entryName naming view reply
      rerolls = do
        Just places <- [Protocol.field "rerolls" carry >>= Protocol.arrayOf]
        Just place <- fmap Protocol.naturalOf places
        pure (Text.pack ("from the roll's reroll " <> show place))
      notes = thrower <> foldMap (fmap event) (Protocol.field "events" carry >>= Protocol.arrayOf) <> rerolls
   in optionName naming view result <> (if Foldable.null notes then Text.empty else Text.pack " (" <> Text.intercalate (Text.pack "; ") notes <> Text.pack ")")

-- | An amount-per-item offer's shape with these amounts in amountLeaves'
-- order, a map leaving out each key that takes none.
fillAmounts :: R.Reply -> [Natural.Type.Natural] -> R.Reply
fillAmounts caps =
  let go reply typed = case reply of
        R.Array items
          | Foldable.all (Maybe.isJust . Protocol.naturalOf) items ->
              let (rest, filled) = Traversable.mapAccumL (\ns item -> swap (go item ns)) typed items
               in (R.Array filled, rest)
          | otherwise ->
              let (rest, filled) = Traversable.mapAccumL (\ns item -> swap (entry item ns)) typed items
               in (R.Array (Maybe.catMaybes filled), rest)
        _ -> case typed of
          n : rest -> (R.Number (toInteger n), rest)
          [] -> (R.Number 0, [])
      entry item typed = case item of
        R.Array [key, value] ->
          let (filled, rest) = go value typed
           in (if Foldable.elem filled [R.Number 0, R.Array []] then Nothing else Just (R.Array [key, filled]), rest)
        _ -> (Nothing, typed)
      swap (a, b) = (b, a)
   in fst . go caps

-- | A key of an amount-per-item offer as the seat reads it: a counter's kind,
-- a stored die result, a recipient, or as an option is named.
amountKeyName :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
amountKeyName naming view key
  | Just kind <- decoded (Codec.CounterKind.codec Codec.Keyword.codec) key = Wording.counterName kind <> Text.pack " counters"
  | Just result <- decoded Codec.StoredResult.codec key = Text.pack ("d" <> show (StoredResult.sides result) <> " showing " <> show (StoredResult.value result))
  | R.Array [R.Text _, _] <- key = recipientName naming view key
  | otherwise = optionName naming view key

-- | What a listed offer tells the seat beside its options, a line each, in
-- the order the offer gives: a cost or mana as Oracle text prints it, a list of who
-- did what as each beside its player, and anything else as an option is named.
-- An empty list says nothing, and whom it is for is `memberNotes`'.
told :: Naming.Naming -> PlayerView.PlayerView -> Text.Text -> R.Reply -> [Text.Text]
told naming view self offer =
  let label key = capitalised (Wording.spaced key)
      value key reply
        | key == Text.pack "cost" = candidateName self reply
        | key == Text.pack "manaCostReducedBy", Just amount <- decoded Codec.ManaCost.codec reply = Wording.manaCost amount
        | key == Text.pack "symbol", Just symbol <- decoded Codec.ManaSymbol.codec reply = Wording.manaCost (ManaCost.MkManaCost [symbol])
        | key == Text.pack "mana", Just mana <- decoded Codec.ManaType.codec reply = Wording.manaType mana
        | Just pairs <- Protocol.arrayOf reply,
          Just named <- traverse byPlayer pairs =
            Text.intercalate (Text.pack "; ") named
        | otherwise = optionName naming view reply
      byPlayer pair = case pair of
        R.Array [player@(R.Text _), what] | Maybe.isNothing (objectOf player) -> Just (playerName naming player <> Text.pack ": " <> optionName naming view what)
        _ -> Nothing
   in case offer of
        R.Object pairs ->
          fmap (\(key, reply) -> label key <> Text.pack ": " <> value key reply) (filter (\(key, reply) -> Foldable.notElem key (fmap Text.pack ["source", "options", "entries", "players", "among", "departed", "member", "least", "most", "names", "costs", "counts", "repeats", "amounts", "floors", "recipients", "counters", "fromOne", "oneKind", "orNone"]) && (reply /= R.Array [])) pairs)
        _ -> []

-- | A value as an offer spells it.
encoded :: Codec.Codec a -> a -> R.Reply
encoded codec = Either.fromRight R.Null . Codec.Reply.fromValue . Codec.encode codec

-- | A ChooseWordSwap offer's words (CR 612.2): those the change may replace,
-- and those it may replace one with (Parun.Engine.TextWord.swappable), each as
-- the answer spells it and named.
wordSwap :: R.Reply -> Maybe ([(R.Reply, Text.Text)], [(R.Reply, Text.Text)])
wordSwap offer = do
  families <- Protocol.field "families" offer >>= decoded (Common.set Codec.WordFamily.codec)
  let words' = filter (\w -> Foldable.any (\x -> TextWord.Engine.choosable x w) families) TextWord.Engine.everyWord
      option w = (encoded Codec.TextWord.codec w, wordName w)
  pure (fmap option words', fmap option (filter (\to -> Foldable.any (\from -> TextWord.Engine.swappable families (newWordOf offer) (from, to)) words') words'))

-- | Whether a ChooseWordSwap offer lets this pair stand (CR 612.2): both words
-- one family's, and the new one allowed (Parun.Engine.TextWord.swappable).
swapAllowed :: R.Reply -> R.Reply -> R.Reply -> Bool
swapAllowed offer from to = Maybe.fromMaybe False $ do
  families <- Protocol.field "families" offer >>= decoded (Common.set Codec.WordFamily.codec)
  pair <- (,) <$> decoded Codec.TextWord.codec from <*> decoded Codec.TextWord.codec to
  pure (TextWord.Engine.swappable families (newWordOf offer) pair)

-- What a ChooseWordSwap offer's new word may be (Parun.Scenario.PromptOffer).
newWordOf :: R.Reply -> NewWord.NewWord
newWordOf offer = case Protocol.field "newWord" offer >>= decoded Codec.TextWord.codec of
  Just word -> NewWord.Exactly word
  Nothing -> NewWord.Another (Maybe.fromMaybe Set.empty (Protocol.field "forbidden" offer >>= decoded (Common.set Codec.TextWord.codec)))

-- | A word a text change swaps, as Oracle text prints it.
wordName :: TextWord.TextWord -> Text.Text
wordName word = case word of
  TextWord.ColorWord c -> Oracle.Filter.color c
  TextWord.SubtypeWord s -> Subtype.subtypeWord s
  TextWord.CardTypeWord t -> Oracle.Filter.cardTypeWord t
