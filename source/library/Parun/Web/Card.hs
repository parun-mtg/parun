{-# LANGUAGE Safe #-}

-- | A card as the board draws it: a tile coloured by the object's colours,
-- with its name, cost, type line, power and toughness and status, and the
-- sheet a tapped tile opens, with its Oracle text and what the seat may do
-- with it.
module Parun.Web.Card where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.ObjectLink as Codec.ObjectLink
import qualified Parun.Engine.Card as Engine.Card
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Subtype as Subtype
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle as Oracle
import qualified Parun.Oracle.Cost as Oracle.Cost
import qualified Parun.Oracle.Face as Oracle.Face
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Normalise as Normalise
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Play.Wording as Wording
import qualified Parun.Scenario.PromptOffer as PromptOffer
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.AffectedBy as AffectedBy
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AwaitedEvent as AwaitedEvent
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Defense as Defense
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectLink as ObjectLink
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PrintedCard as PrintedCard
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Status as Status
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Vanguard as Vanguard
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Web.Art as Art
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Catalog as Catalog
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Icon as Icon
import qualified Parun.Web.Mana as Mana
import qualified Parun.Web.Printed as Printed
import qualified Parun.Web.Rarity as Web.Rarity
import qualified Parun.Web.Side as Side

-- | How a tile looks beyond the object itself, and what tapping it sends.
data Cue msg = MkCue
  { -- | Extra classes: "playable", "choosable", "chosen", "offered", "reads",
    -- `remembered`.
    marks :: [String],
    tap :: msg,
    -- | What a pointer resting on the tile sends, what leaving it does, and
    -- what a long press or a right click does (page.js's "peek", "unpeek"
    -- and "read"), where the tile previews its sheet and opens it without
    -- what a tap does.
    peek :: Maybe (msg, msg, msg),
    -- | What a double tap or a drag onto the table sends (page.js's "cast"):
    -- playing the card in hand, where there is one way to.
    cast :: Maybe msg,
    -- | What the question's picks so far would have the tile attack, block
    -- or target, drawn dashed until they are answered (proposing).
    proposed :: [Pointer]
  }
  deriving (Eq, Show)

-- | An arrow from a tile: to what it attacks (CR 508.1b), blocks (CR
-- 509.1a) or targets (CR 115.1).
data Pointer
  = MkAttacks AttackTarget.AttackTarget
  | MkBlocks ObjectId.ObjectId
  | MkTargets Recipient.Recipient
  deriving (Eq, Show)

-- | The mark of a card the seat saw earlier and cannot see now
-- (SeatView.knownHand).
remembered :: String
remembered = "remembered"

-- | Whether the prompt lets the seat pick the tile's object.
picking :: Cue msg -> Bool
picking = Foldable.any (\m -> Foldable.elem m ["choosable", "chosen", "focused", "offered"]) . marks

-- | A back for a card the seat cannot see (CR 402.3), of which the view says
-- only that it is there: no button, and naming no object.
unseen :: Html.Html msg
unseen = Element.el "span" ["card-back"] [] [Element.string "Hidden card"]

-- | Whether an object is a back, with no sheet to read: a face-down card in a
-- public zone the seat may not look at (CR 406.3a).
hidden :: ObjectView.ObjectView -> Bool
hidden o = Maybe.isNothing (ObjectView.characteristics o) && Maybe.isNothing (ObjectView.face o)

-- | An object's tile: its name and cost, type line, keywords, and a foot of
-- its status and stats.
tile :: Naming.Naming -> PlayerView.PlayerView -> Cue msg -> ObjectView.ObjectView -> Html.Html msg
tile naming view cue o = case ObjectView.characteristics o of
  -- A back is in a public zone (CR 400.2), its id every seat's, and a move
  -- in or out of it is witnessed only where every seat saw the card leave
  -- or arrive (Parun.Engine.Visibility.witnessed): objectData names nothing
  -- a seat could follow through a hidden zone.
  Nothing
    | hidden o ->
        Element.el
          "button"
          (["card", "back"] <> marks cue <> tapped o)
          ([Element.attr "type" (Text.pack "button"), Element.on "click" (tap cue)] <> objectData view o)
          [Element.el "span" ["name"] [] [Element.string "Hidden card"]]
  _ ->
    Element.el
      "button"
      ( ["card", colour (MkLive o)]
          <> marks cue
          <> tapped o
          <> combat view o
          <> ( do
                 Monad.guard (sickNow view o)
                 ["sick"]
             )
          <> (Monad.guard (not (Foldable.null (targetedBy view (ObjectView.object o)))) *> ["targeted"])
      )
      ([Element.attr "type" (Text.pack "button"), Element.attr "aria-label" (summary naming view cue o), Element.on "click" (tap cue)] <> (Monad.guard (Foldable.elem remembered (marks cue)) *> [Element.attr "title" (Text.pack "Seen earlier")]) <> peeking cue <> objectData view o <> proposing cue)
      ( foldMap (pure . Art.art) (artName view o)
          <> [ Element.el "span" ["top"] [] $ [Element.el "span" ["name"] [] [Element.text (Wording.nameOf view o)]] <> foldMap (pure . Mana.cost) (ObjectView.characteristics o >>= ProjectedCharacteristics.manaCost),
               -- Every tile has the same lines, each empty or cut short rather than
               -- moved or wrapped, so a row of them is one height; page.js's fold
               -- holds back the badges the foot's line has no room for, which
               -- `summary` and the sheet say all the same.
               Element.el "span" ["type"] [] (legendMark o <> [Element.text (typeLine o)]),
               Element.el "span" ["keywords"] [] [Element.text (Text.intercalate (Text.pack ", ") (tileKeywords o))],
               Element.el "span" ["tile-foot"] [] (states naming view o <> badges o <> stats o)
             ]
      )

-- | The name a tile's picture (Parun.Web.Art) is drawn from: its card's,
-- or an ability's source's; none where the seat sees no name, as for a
-- face-down permanent (CR 708.2a).
artName :: PlayerView.PlayerView -> ObjectView.ObjectView -> Maybe Text.Text
artName view o =
  let named c = if Set.null (ProjectedCharacteristics.names c) then Nothing else Just (PromptOffer.namesText (ProjectedCharacteristics.names c))
      ofSource oid = case Map.lookup oid (Wording.objects view) of
        Just source -> artName view source
        Nothing -> Map.lookup oid (Wording.snapshots view) >>= named
   in case ObjectView.ability o of
        Just a -> Monad.mplus (AbilityView.source a >>= ofSource) (fmap CardName.unwrap (AbilityView.hiddenSource a))
        Nothing -> ObjectView.characteristics o >>= named

-- | The tile's object and what page.js reads off it: the objects it was
-- before a move the seat witnessed (movedFrom), which it slides the tile
-- from, and what it draws arrows to: what it targets (CR 115.1), attacks
-- (CR 508.1b) or blocks (CR 509.1a), objects by id and players as "p" and
-- their seat.
objectData :: PlayerView.PlayerView -> ObjectView.ObjectView -> [Attribute.Attribute msg]
objectData view o =
  let oid = ObjectView.object o
   in Element.attr objectAttribute (objectToken oid)
        : listedAttribute fromAttribute (fmap objectToken (movedFrom view oid))
          <> pointing "" (pointers view o)

-- | The arrows from an object's tile that the board draws solid: what it
-- targets (CR 115.1), attacks (CR 508.1b) or blocks (CR 509.1a).
pointers :: PlayerView.PlayerView -> ObjectView.ObjectView -> [Pointer]
pointers view o =
  let oid = ObjectView.object o
   in fmap MkTargets (ObjectView.targets o)
        <> foldMap (pure . MkAttacks) (Map.lookup oid (PlayerView.attackers view))
        <> fmap MkBlocks (Map.keys (Map.filter (Set.member oid) (PlayerView.blockers view)))

-- | The objects the board's arrows end at, solid (pointers) or proposed by
-- a cue: a tile page.js must find by its data-object.
pointedAt :: PlayerView.PlayerView -> (ObjectView.ObjectView -> Cue msg) -> Set.Set ObjectId.ObjectId
pointedAt view cue =
  Set.fromList $ do
    o <- Map.elems (Wording.objects view)
    pointer <- pointers view o <> proposed (cue o)
    Right x <- ends pointer
    pure x

-- | The cue's proposed arrows, as page.js reads them (data-proposed-targets,
-- data-proposed-attacks, data-proposed-blocks), drawn as objectData's are.
proposing :: Cue msg -> [Attribute.Attribute msg]
proposing = pointing "proposed-" . proposed

-- | Arrows as an attribute per kind present, its tokens objects by id and
-- players as "p" and their seat.
pointing :: String -> [Pointer] -> [Attribute.Attribute msg]
pointing prefix arrows =
  let player = Text.pack . ('p' :) . show . PlayerId.unwrap
      listed name pick = listedAttribute ("data-" <> prefix <> name) (fmap (either player objectToken) (Foldable.concatMap ends (filter pick arrows)))
      targets pointer = case pointer of MkTargets _ -> True; _ -> False
      attacks pointer = case pointer of MkAttacks _ -> True; _ -> False
      blocks pointer = case pointer of MkBlocks _ -> True; _ -> False
   in listed "targets" targets
        <> listed "attacks" attacks
        <> listed "blocks" blocks

-- | Where an arrow ends: a player, or an object by id.
ends :: Pointer -> [Either PlayerId.PlayerId ObjectId.ObjectId]
ends pointer = case pointer of
  MkTargets r -> case r of
    Recipient.ToCreature x -> [Right x]
    Recipient.ToPlaneswalker x -> [Right x]
    Recipient.ToBattle x -> [Right x]
    Recipient.ToObject x -> [Right x]
    Recipient.ToPlayer p -> [Left p]
    Recipient.ToPile _ -> []
    Recipient.ToTracker _ -> []
  MkAttacks t -> case t of
    AttackTarget.OfPlayer p -> [Left p]
    AttackTarget.OfPlaneswalker x -> [Right x]
    AttackTarget.OfBattle x -> [Right x]
  MkBlocks x -> [Right x]

objectToken :: ObjectId.ObjectId -> Text.Text
objectToken = Text.pack . show . ObjectId.unwrap

-- | The attributes of objectData naming a tile's object rather than
-- describing it, which tiles the seat cannot tell apart differ by.
identifying :: [Text.Text]
identifying = fmap Text.pack [objectAttribute, fromAttribute]

objectAttribute :: String
objectAttribute = "data-object"

fromAttribute :: String
fromAttribute = "data-from"

-- | The objects a move this turn or last left behind as this one (CR 400.7),
-- where the seat witnessed it: every departure behind any arrival, so a
-- melded permanent names each card melded into it (CR 701.42a) and each card
-- a melded or merged permanent splits into names it (CR 713.8, 731.3).
movedFrom :: PlayerView.PlayerView -> ObjectId.ObjectId -> [ObjectId.ObjectId]
movedFrom view oid =
  let departed logged = case LoggedEvent.event logged of
        GameEvent.Moved m | Foldable.elem oid (Moved.arrivals m) -> Just (Foldable.toList (Moved.departures m))
        _ -> Nothing
   in Maybe.fromMaybe [] (Maybe.listToMaybe (Maybe.mapMaybe departed (PlayerView.witnessed view <> PlayerView.witnessedLastTurn view)))

-- | The attribute listing the tokens, none where there are none.
listedAttribute :: String -> [Text.Text] -> [Attribute.Attribute msg]
listedAttribute name tokens = Monad.guard (not (Foldable.null tokens)) *> [Element.attr name (Text.unwords tokens)]

-- | A zone chip's traffic, as page.js reads it: the objects that witnessed
-- moves into the seat's zone left behind (data-took) and, in the same order,
-- those the moves made (data-got), and those that moves out of it made
-- (data-gave).
traffic :: PlayerView.PlayerView -> PlayerId.PlayerId -> Zone.Zone -> [Attribute.Attribute msg]
traffic view pid z =
  let (arrived, gave) = zoneTraffic view pid z
      listed name = listedAttribute name . fmap objectToken
   in listed "data-took" (fmap fst arrived) <> listed "data-got" (fmap snd arrived) <> listed "data-gave" gave

-- | The witnessed moves into the seat's zone this turn or last, each as the
-- object it left behind and the one it made, and the objects that moves out
-- of it made (CR 400.7), by the arrival's owner, whose zone it is (CR 400.3).
zoneTraffic :: PlayerView.PlayerView -> PlayerId.PlayerId -> Zone.Zone -> ([(ObjectId.ObjectId, ObjectId.ObjectId)], [ObjectId.ObjectId])
zoneTraffic view pid z =
  let change logged = case LoggedEvent.event logged of
        GameEvent.Moved m | fmap ObjectSnapshot.owner (Moved.arrived m) == Just pid -> Just (Moved.change m)
        _ -> Nothing
      changes = Maybe.mapMaybe change (PlayerView.witnessed view <> PlayerView.witnessedLastTurn view)
   in (fmap (\c -> (ZoneChange.departed c, ZoneChange.object c)) (filter ((== z) . ZoneChange.to) changes), fmap ZoneChange.object (filter ((== z) . ZoneChange.from) changes))

-- | Whether the object attacks or blocks (CR 508.1, 509.1).
combat :: PlayerView.PlayerView -> ObjectView.ObjectView -> [String]
combat view o =
  let oid = ObjectView.object o
   in ( do
          Monad.guard (Map.member oid (PlayerView.attackers view))
          ["attacking"]
      )
        <> (Monad.guard (Foldable.any (Set.member oid) (PlayerView.blockers view)) *> ["blocking"])

-- | The player an attack comes at: the one attacked, or the attacked
-- planeswalker's controller or battle's protector (CR 508.5, 310.9d).
defending :: PlayerView.PlayerView -> AttackTarget.AttackTarget -> Maybe PlayerId.PlayerId
defending view target = case target of
  AttackTarget.OfPlayer p -> Just p
  AttackTarget.OfPlaneswalker x -> Map.lookup x (Wording.objects view) >>= ObjectView.controller
  AttackTarget.OfBattle x -> Map.lookup x (Wording.objects view) >>= ObjectView.protector

-- | What an attacker's tile says (CR 508.1b): what it attacks, where that is
-- a permanent or one of several players still in the game, else that it does.
attackingWhat :: Naming.Naming -> PlayerView.PlayerView -> AttackTarget.AttackTarget -> (String, String)
attackingWhat naming view target =
  let player p = if Just p == PlayerView.viewer view then "you" else Text.unpack (Wording.player naming p)
      permanent x = maybe "a permanent" (Text.unpack . Wording.nameOf view) (Map.lookup x (Wording.objects view))
      playing = filter ((== Status.Playing) . SeatView.status) (PlayerView.seats view)
      named = case target of
        AttackTarget.OfPlayer p -> Monad.guard (Foldable.length playing > 2) *> Just (player p)
        AttackTarget.OfPlaneswalker x -> Just (permanent x)
        AttackTarget.OfBattle x -> Just (permanent x)
   in case named of
        Nothing -> ("Attacking", "Attacking")
        Just what -> ("\x2192 " <> what, "Attacking " <> what)

-- | Whether the object is summoning sick where that can matter (CR 302.6):
-- on its controller's turn, when it could attack, and otherwise only while
-- it has an ability with {T} or {Q} in its cost.
sickNow :: PlayerView.PlayerView -> ObjectView.ObjectView -> Bool
sickNow view o =
  let tapAbility c =
        not (Foldable.null (Subtype.intrinsicManaOf c))
          || Foldable.any (Foldable.any (\x -> Foldable.elem x [CostComponent.TapThis, CostComponent.UntapThis]) . Cost.components . ActivatedAbility.cost) (ProjectedCharacteristics.activatedAbilities c)
   in ObjectView.summoningSick o
        && (ObjectView.controller o == Just (PlayerView.active view) || Foldable.any tapAbility (ObjectView.characteristics o))

-- | The states a tile spells out: attacking, blocking, summoning sick, its
-- designations (marked), its choices (chosen) and its links (linked).
states :: Naming.Naming -> PlayerView.PlayerView -> ObjectView.ObjectView -> [Html.Html msg]
states naming view o =
  let shown cls label tip = Element.el "span" ["badge", "state", cls] [Element.attr "title" (Text.pack tip)] [Element.string label]
      kinds = combat view o
      by = targetedBy view (ObjectView.object o)
   in ( do
          Monad.guard (not (Foldable.null by))
          [shown "target" "Target" ("Targeted by " <> Text.unpack (Wording.listing by))]
      )
        <> ( do
               Just target <- [Map.lookup (ObjectView.object o) (PlayerView.attackers view)]
               [uncurry (shown "attack") (attackingWhat naming view target)]
           )
        <> ( do
               Monad.guard (Foldable.elem "blocking" kinds)
               [shown "block" "Blocking" "Blocking"]
           )
        <> ( do
               Monad.guard (sickNow view o)
               [shown "sick" "Sick" "Summoning sick: can't attack or tap yet (CR 302.6)"]
           )
        <> fmap (uncurry (shown "marked")) (marked naming o)
        <> fmap (uncurry (shown "chosen-value")) (chosen naming view o)
        <> fmap (\(label, tip) -> shown "linked" label (Text.unpack tip)) (linked view o)

-- | The designations an object has, short and spelled out: the
-- Ring-bearer (CR 701.54b), a Class's level (CR 717.2b), a Room's unlocked
-- halves (CR 709.5c), a dungeon's room (CR 309.4), a card on an adventure
-- (CR 716.3d), the rest (Parun.Types.Designation), what a copy effect
-- covers (CR 707.2) and a commander's tax (CR 903.8).
marked :: Naming.Naming -> ObjectView.ObjectView -> [(String, String)]
marked naming o =
  (Monad.guard (Maybe.isJust (ObjectView.ringBearerFor o)) *> [("Ring-bearer", "The Ring-bearer: legendary, and harder to block (CR 701.54)")])
    <> ( do
           Just p <- [ObjectView.protector o]
           pure ("Protected by " <> Text.unpack (Wording.player naming p), "Its protector, who may block for it and whom it can't attack (CR 310.9)")
       )
    <> ( do
           Just l <- [ObjectView.classLevel o]
           pure ("Level " <> show (ClassLevel.unwrap l), "Class level " <> show (ClassLevel.unwrap l) <> " (CR 717)")
       )
    <> ( do
           Monad.guard (not (Set.null (ObjectView.unlockedHalves o)))
           let label = case Set.toList (ObjectView.unlockedHalves o) of
                 [RoomHalf.LeftHalf] -> "Left door unlocked"
                 [RoomHalf.RightHalf] -> "Right door unlocked"
                 _ -> "Both doors unlocked"
           [(label, label <> " (CR 709.5)")]
       )
    <> ( do
           Just r <- [ObjectView.ventureRoom o]
           pure ("Room " <> show (RoomIndex.unwrap r + 1), "The venture marker is on room " <> show (RoomIndex.unwrap r + 1) <> " (CR 309.4)")
       )
    <> ( do
           Monad.guard (ObjectView.onAdventure o)
           [("On an adventure", "On an adventure: it may be played from exile, though not as its Adventure (CR 716.3d)")]
       )
    <> fmap (\d -> Monad.join (,) (designationWord d <> foldMap (\n -> " " <> show n) (Map.lookup d (ObjectView.designationValues o)))) (Set.toList (ObjectView.designations o))
    <> ( do
           Monad.guard (not (Map.null (ObjectView.tracker o)))
           let worded place = case place of
                 TrackerPlace.Numbered n -> show n
                 TrackerPlace.Worded word -> Text.unpack word
                 TrackerPlace.OfPlayer p -> Text.unpack (Wording.player naming p)
               mark (place, n) = worded place <> (if n == 1 then "" else " \215" <> show n)
               places = List.intercalate ", " (fmap mark (Map.toList (ObjectView.tracker o)))
           pure ("Tracker: " <> places, "Marked on its printed tracker: " <> places)
       )
    <> ( do
           Just n <- [ObjectView.beneathCopy o]
           pure ("Copy", "A copy: beneath the copy effect, it is " <> Text.unpack (CardName.unwrap n) <> " (CR 707.2)")
       )
    <> do
      Just tax <- [ObjectView.commanderTax o]
      let mana = Foldable.sum (do ManaSymbol.Generic n <- foldMap ManaCost.unwrap (Cost.mana tax); pure n)
          life = Foldable.sum (do CostComponent.PayLife (CostAmount.Fixed n) <- Cost.components tax; pure n)
          more amount = "Costs " <> amount <> " more to cast from the command zone (CR 903.8)"
      (Monad.guard (mana > 0) *> [("Tax +" <> show mana, more ("{" <> show mana <> "}"))])
        <> (Monad.guard (life > 0) *> [("Tax +" <> show life <> " life", more (show life <> " life"))])

-- | The choices an object holds (CR 607.2d), short and spelled out: a
-- creature type, colour, card type, name, card, player, number or objects, each
-- acquisition's (CR 607.5) alike.
chosen :: Naming.Naming -> PlayerView.PlayerView -> ObjectView.ObjectView -> [(String, String)]
chosen naming view o =
  let -- Every acquisition's choice of one kind.
      each :: (ObjectChoices.ObjectChoices -> Map.Map k a) -> (a -> [(String, String)]) -> [(String, String)]
      each field f = Foldable.concatMap f (Map.elems (field (ObjectView.chosen o)))
      joined = List.intercalate ", "
      typeWord = Text.unpack . Subtype.subtypeWord
      seat = Text.unpack . Wording.player naming
      objects = Text.unpack . Wording.listing . fmap (Wording.named view) . Set.toList
      -- Each player's names, "Player 2 named" where more than one player named.
      named byPlayer =
        do
          (p, ns) <- Map.toList byPlayer
          Monad.guard (not (Set.null ns))
          let list = joined (fmap (Text.unpack . CardName.unwrap) (Set.toList ns))
          let label = "Named " <> list
          pure (label, if Map.size byPlayer > 1 then seat p <> " named " <> list else label)
      -- The chosen types in order, each under its chooser where several players
      -- chose, `named`'s wording.
      typed types =
        let word = typeWord . ChosenSubtype.subtype
            w = joined (fmap word (NonEmpty.toList types))
            several = Set.size (Set.fromList (fmap ChosenSubtype.chooser (NonEmpty.toList types))) > 1
         in if several
              then fmap (\t -> (word t, seat (ChosenSubtype.chooser t) <> " chose " <> word t)) (NonEmpty.toList types)
              else [(w, "Chosen type: " <> w)]
      picked which p = case which of
        PlayerChoice.ChosenPlayer _ -> (seat p, "Chosen player: " <> seat p)
        PlayerChoice.OtherChosenPlayers _ -> (seat p, "Chosen player: " <> seat p)
        PlayerChoice.Promised _ _ -> ("Gift: " <> seat p, "Gift promised to " <> seat p <> " (CR 702.174a)")
        PlayerChoice.SecretChooser -> ("Chosen secretly", seat p <> " chose secretly")
        PlayerChoice.Targeted _ _ -> (seat p, "Targeted player: " <> seat p)
   in ListUtils.nubOrd $
        each ObjectChoices.subtype typed
          <> each
            ObjectChoices.colors
            ( \cs ->
                let w = joined (fmap (Text.unpack . Oracle.Filter.colorWord) (Set.toList cs))
                 in (Monad.guard (not (Set.null cs)) *> [(w, "Chosen color: " <> w)])
            )
          <> each ObjectChoices.colorless (const [("Colorless", "Chosen: colorless")])
          <> each ObjectChoices.cardType (\ts -> let w = joined (fmap (Text.unpack . Oracle.Filter.cardTypeWord) (NonEmpty.toList ts)) in [(w, "Chosen card type: " <> w)])
          <> each ObjectChoices.keyword (foldMap (\w -> [(Text.unpack w, "Chosen keyword: " <> Text.unpack w)]) . Maybe.listToMaybe . Oracle.Keyword.printed (Text.pack "this creature"))
          <> each ObjectChoices.printed (foldMap (\(quality, w) -> [(Text.unpack w, "Chosen " <> (case quality of PrintedQuality.Watermark -> "watermark"; PrintedQuality.Set -> "set"; PrintedQuality.Artist -> "artist"; PrintedQuality.Border -> "border"; PrintedQuality.Rarity -> "rarity") <> ": " <> Text.unpack w)]) . Map.toList)
          <> each ObjectChoices.names named
          <> fmap ((\w -> (w, "Chosen card: " <> w)) . Text.unpack . CardName.unwrap) (Map.elems (ObjectView.chosenCardNames o))
          <> each ObjectChoices.players (fmap (uncurry picked) . Map.toList)
          <> each ObjectChoices.number (\ns -> let w = joined (fmap show (NonEmpty.toList ns)) in [(w, "Chosen number: " <> w)])
          <> each ObjectChoices.numberBy (fmap (\(p, n) -> (seat p <> ": " <> show n, seat p <> " chose number " <> show n)) . Map.toList)
          <> each
            ObjectChoices.objects
            (\ids -> Monad.guard (not (Set.null ids)) *> [("Chose " <> objects ids, "Chosen: " <> objects ids)])

designationWord :: Designation.Designation -> String
designationWord d = case d of
  Designation.Renowned -> "Renowned"
  Designation.Monstrous -> "Monstrous"
  Designation.Suspected -> "Suspected"
  Designation.Soospected -> "Soospected"
  Designation.Solved -> "Solved"
  Designation.Saddled -> "Saddled"
  Designation.Prepared -> "Prepared"
  Designation.Harnessed -> "Harnessed"
  Designation.Embalmed -> "Embalmed"
  Designation.AlphaSector -> "Alpha sector"
  Designation.BetaSector -> "Beta sector"
  Designation.GammaSector -> "Gamma sector"
  Designation.Sprocket1 -> "Sprocket 1"
  Designation.Sprocket2 -> "Sprocket 2"
  Designation.Sprocket3 -> "Sprocket 3"
  Designation.SharedFeelings -> "Shared its feelings"
  Designation.Stage -> "Stage"

-- | What on the stack targets the object, by name (CR 601.2c, 602.2b, 603.3d).
targetedBy :: PlayerView.PlayerView -> ObjectId.ObjectId -> [Text.Text]
targetedBy view oid =
  let aims target r = case r of
        Recipient.ToCreature x -> x == target
        Recipient.ToPlaneswalker x -> x == target
        Recipient.ToBattle x -> x == target
        Recipient.ToObject x -> x == target
        Recipient.ToPlayer _ -> False
        Recipient.ToPile _ -> False
        Recipient.ToTracker _ -> False
   in do
        item <- PlayerView.stack view
        Monad.guard (Foldable.any (aims oid) (ObjectView.targets item))
        pure (Wording.nameOf view item)

-- | The object at a link's other end (Parun.Types.ObjectLink).
linkEnd :: ObjectLink.ObjectLink -> ObjectId.ObjectId
linkEnd link = case link of
  ObjectLink.ExiledWith oid -> oid
  ObjectLink.ReturnsWhenLeaves oid -> oid
  ObjectLink.Haunts oid -> oid
  ObjectLink.EncodedOn oid -> oid
  ObjectLink.HostedAt oid -> oid
  ObjectLink.PhasedOutWith oid -> oid
  ObjectLink.PairedWith oid -> oid
  ObjectLink.PreparedCopyOf oid -> oid
  ObjectLink.CreatedBy oid -> oid
  ObjectLink.SideOf _ oid -> oid

-- | How an object an effect set aside "until" an event comes back: a
-- phased-out one phases in (CR 610.4), any other returns (CR 610.3).
comeback :: Bool -> String
comeback phased = if phased then "Phases in" else "Returns"

-- | Whether the object is phased out (CR 702.26b).
isPhasedOut :: PlayerView.PlayerView -> ObjectView.ObjectView -> Bool
isPhasedOut view o = Foldable.any ((== ObjectView.object o) . ObjectView.object) (PlayerView.phasedOut view)

-- | The event naming no object that brings the object back, in full.
awaited :: Naming.Naming -> PlayerView.PlayerView -> ObjectView.ObjectView -> [Text.Text]
awaited naming view o = do
  event <- Maybe.maybeToList (ObjectView.awaiting o)
  pure . (Text.pack (comeback (isPhasedOut view o) <> " when ") <>) $ case event of
    AwaitedEvent.OpponentCrowned pid -> Text.pack "an opponent of " <> Wording.player naming pid <> Text.pack " becomes the monarch"
    AwaitedEvent.Planeswalked -> Text.pack "a player planeswalks"
    AwaitedEvent.DieRolled awaiting -> Wording.awaitedRoll naming awaiting

-- | A link's words on the object carrying it, short for a tile and in full,
-- naming its other end; `phased` when that object is phased out.
dependentWords :: Bool -> ObjectLink.ObjectLink -> Text.Text -> (String, Text.Text)
dependentWords phased link other = case link of
  ObjectLink.ExiledWith _ -> ("Exiled", Text.pack "Exiled with " <> other)
  ObjectLink.ReturnsWhenLeaves _ -> (comeback phased, Text.pack (comeback phased <> " when ") <> other <> Text.pack " leaves the battlefield")
  ObjectLink.Haunts _ -> ("Haunting", Text.pack "Haunts " <> other)
  ObjectLink.EncodedOn _ -> ("Encoded", Text.pack "Encoded on " <> other)
  ObjectLink.HostedAt _ -> ("Hosted", Text.pack "Hosted at " <> other)
  ObjectLink.PhasedOutWith _ -> ("Rode", Text.pack "Has been phased out with " <> other)
  ObjectLink.PairedWith _ -> ("Paired", Text.pack "Paired with " <> other)
  ObjectLink.PreparedCopyOf _ -> ("Prepared copy", Text.pack "Prepared copy of " <> other)
  ObjectLink.CreatedBy _ -> ("Created", Text.pack "Created by " <> other)
  ObjectLink.SideOf side _ -> case side of
    SeatSide.Leftward -> ("Left", Text.pack "To the left of " <> other)
    SeatSide.Rightward -> ("Right", Text.pack "To the right of " <> other)

-- | A link's words on its other end, short for a tile and in full, naming
-- every object carrying it, `phased` when they are phased out; none for a
-- pairing, which each end carries.
holderWords :: Bool -> ObjectLink.ObjectLink -> [Text.Text] -> Maybe (String, Text.Text)
holderWords phased link dependents =
  let count = show (Foldable.length dependents)
      listed = Wording.listing dependents
   in case link of
        ObjectLink.ExiledWith _ -> Just ("Exiling " <> count, Text.pack "Exiled with it: " <> listed)
        ObjectLink.ReturnsWhenLeaves _ -> Just ("Holding " <> count, Text.pack (comeback phased <> " when it leaves the battlefield: ") <> listed)
        ObjectLink.Haunts _ -> Just ("Haunted", Text.pack "Haunted by " <> listed)
        ObjectLink.EncodedOn _ -> Just ("Encoded " <> count, Text.pack "Encoded on it: " <> listed)
        ObjectLink.HostedAt _ -> Just ("Hosting " <> count, Text.pack "Hosted at it: " <> listed)
        ObjectLink.PhasedOutWith _ -> Just ("Phased out " <> count, Text.pack "Has phased out: " <> listed)
        ObjectLink.PairedWith _ -> Nothing
        ObjectLink.PreparedCopyOf _ -> Just ("Prepared", Text.pack "Its prepared copy: " <> listed)
        ObjectLink.CreatedBy _ -> Just ("Created " <> count, Text.pack "Created by it: " <> listed)
        ObjectLink.SideOf side _ -> Just $ case side of
          SeatSide.Leftward -> ("Left " <> count, Text.pack "To its left: " <> listed)
          SeatSide.Rightward -> ("Right " <> count, Text.pack "To its right: " <> listed)

-- | The objects in the view carrying a link to `oid`, by relation, each with
-- one of the links.
linkedFrom :: PlayerView.PlayerView -> ObjectId.ObjectId -> [(ObjectLink.ObjectLink, [ObjectView.ObjectView])]
linkedFrom view oid =
  Map.elems $
    Map.fromListWith
      (\(_, later) (link, earlier) -> (link, earlier <> later))
      ( do
          d <- Map.elems (Wording.objects view)
          link <- Foldable.toList (ObjectView.links d)
          Monad.guard (linkEnd link == oid)
          pure (Codec.ObjectLink.tagOf link, (link, [d]))
      )

-- | An object's links both ways, short for a tile and in full: its own,
-- naming their other ends, then those naming it, a relation each. A
-- face-down card the seat may not look at is "a face-down card" (CR 406.3).
linked :: PlayerView.PlayerView -> ObjectView.ObjectView -> [(String, Text.Text)]
linked view o =
  let dependentName d
        | Maybe.isNothing (ObjectView.characteristics d) && Maybe.isNothing (ObjectView.face d) = Text.pack "a face-down card"
        | otherwise = Wording.nameOf view d
   in fmap (\link -> dependentWords (isPhasedOut view o) link (Wording.named view (linkEnd link))) (Foldable.toList (ObjectView.links o))
        <> Maybe.mapMaybe (\(link, ds) -> holderWords (Foldable.any (isPhasedOut view) ds) link (fmap dependentName ds)) (linkedFrom view (ObjectView.object o))

-- | What affects the object (CR 611), a line for each source and what the
-- reader is told of how long it lasts: the kinds of change, by layer (CR
-- 613.1), then the rules changed (CR 613.11);
-- and a line for each delayed trigger referring to it (CR 603.7c). An effect its own ability left says so.
affected :: Naming.Naming -> PlayerView.PlayerView -> ObjectView.ObjectView -> [Text.Text]
affected naming view o =
  let own source = source == Just (ObjectView.object o)
      worded entry = (AffectedBy.source entry, fmap (Wording.lasting naming view (ObjectView.object o)) (AffectedBy.expiry entry))
      -- Two effects of one known source that last alike are one line; two
      -- hidden sources may be two cards.
      alike a b = Maybe.isJust (AffectedBy.source a) && worded a == worded b
      gathered = Foldable.foldl' joined [] (ObjectView.affectedBy o)
      joined entries entry = case break (alike entry) entries of
        (before, same : after) -> before <> (same {AffectedBy.layers = Set.union (AffectedBy.layers same) (AffectedBy.layers entry), AffectedBy.rules = Set.union (AffectedBy.rules same) (AffectedBy.rules entry), AffectedBy.triggers = Set.union (AffectedBy.triggers same) (AffectedBy.triggers entry)} : after)
        (before, []) -> before <> [entry]
      sourced entry
        | own (AffectedBy.source entry) = Text.pack "its own ability"
        | Just name <- AffectedBy.name entry = CardName.unwrap name
        | Just source <- AffectedBy.source entry = Maybe.fromMaybe (Text.pack "a face-down card") (Wording.knownName view source)
        | otherwise = Text.pack "a hidden card"
      kinds entry =
        Text.intercalate (Text.pack ", ") $
          fmap Text.pack (ListUtils.nubOrd (fmap layerWord (Set.toAscList (AffectedBy.layers entry))))
            <> fmap (Wording.ruled naming view) (Set.toAscList (AffectedBy.rules entry))
      noted :: Maybe Text.Text -> Text.Text
      noted = foldMap (\words' -> Text.pack " (" <> words' <> Text.pack ")")
      altered entry =
        let what = kinds entry
         in Monad.guard (not (Text.null what)) *> [Text.pack "Affected by " <> sourced entry <> Text.pack ": " <> what <> noted (snd (worded entry))]
      waits entry = fmap (\at -> Text.pack "Delayed trigger from " <> sourced entry <> noted (fmap (Wording.nextStep naming view) at)) (Set.toAscList (AffectedBy.triggers entry))
   in foldMap (\entry -> altered entry <> waits entry) gathered

-- | The kind of change made in a layer (CR 613.1), each sublayer of the
-- seventh alike.
layerWord :: Layer.Layer -> String
layerWord layer = case layer of
  Layer.Intensity -> "intensity"
  Layer.Copy -> "copy"
  Layer.Control -> "control"
  Layer.Text -> "text"
  Layer.Type -> "type"
  Layer.Color -> "color"
  Layer.Ability -> "abilities"
  Layer.CharacteristicPT -> "power and toughness"
  Layer.SetPT -> "power and toughness"
  Layer.ModifyPT -> "power and toughness"
  Layer.SwitchPT -> "power and toughness"
  Layer.Rules -> "rules"

-- | The objects linked to `oid` either way, which the board marks while
-- `oid`'s sheet is open or previewed.
linkedTo :: PlayerView.PlayerView -> ObjectId.ObjectId -> Set.Set ObjectId.ObjectId
linkedTo view oid =
  Set.fromList (foldMap (fmap linkEnd . Foldable.toList . ObjectView.links) (Map.lookup oid (Wording.objects view)))
    <> Set.fromList
      ( do
          (_, ds) <- linkedFrom view oid
          d <- ds
          pure (ObjectView.object d)
      )

-- | What on the stack targets the player, by name.
targetingPlayer :: PlayerView.PlayerView -> PlayerId.PlayerId -> [Text.Text]
targetingPlayer view pid = fmap (Wording.nameOf view) (filter (Foldable.elem (Recipient.ToPlayer pid) . ObjectView.targets) (PlayerView.stack view))

-- | The keyword abilities the object has now, as Oracle text prints each;
-- granted ones included.
keywords :: ObjectView.ObjectView -> [Text.Text]
keywords o = case ObjectView.characteristics o of
  Nothing -> []
  Just c ->
    let self = Wording.selfName (ProjectedCharacteristics.names c)
     in ListUtils.nubOrd (Foldable.concatMap (take 1 . Oracle.Keyword.printed self) (Map.keys (ProjectedCharacteristics.keywords c)))

-- | The keywords short enough for a tile; the sheet lists them all.
tileKeywords :: ObjectView.ObjectView -> [Text.Text]
tileKeywords = filter (\t -> Text.length t <= 18 && not (Text.any (== '{') t)) . keywords

-- | The handlers a previewing tile has, that of one played by a double tap or
-- a drag, marked data-cast, and the mark (data-read) telling
-- page.js its long press reads it.
peeking :: Cue msg -> [Attribute.Attribute msg]
peeking cue = foldMap (\(on, off, open) -> [Element.on "peek" on, Element.on "unpeek" off, Element.on "read" open, Element.attr "data-read" Text.empty]) (peek cue) <> foldMap (\play -> [Element.on "cast" play, Element.attr "data-cast" Text.empty]) (cast cue)

-- | The tile read aloud: its name, type and keywords, power and toughness,
-- loyalty and defense, all its badges say, folded or not, and what tapping it
-- does.
summary :: Naming.Naming -> PlayerView.PlayerView -> Cue msg -> ObjectView.ObjectView -> Text.Text
summary naming view cue o =
  let pt = case ObjectView.characteristics o of
        Just c | Just p <- ProjectedCharacteristics.power c, Just t <- ProjectedCharacteristics.toughness c -> [Text.pack (show p <> "/" <> show t)]
        _ -> foldMap (\(p, t) -> [Text.pack ("printed " <> show p <> "/" <> show t)]) (ObjectView.printedPowerToughness o)
      doing =
        (Monad.guard (ObjectView.tapped o == TapState.Tapped) *> [Text.pack "tapped"])
          <> ( do
                 Just target <- [Map.lookup (ObjectView.object o) (PlayerView.attackers view)]
                 [Prose.decapitalise (Text.pack (snd (attackingWhat naming view target)))]
             )
          <> ( do
                 Monad.guard (Foldable.elem "blocking" (combat view o))
                 [Text.pack "blocking"]
             )
          <> ( do
                 Monad.guard (sickNow view o)
                 [Text.pack "summoning sick"]
             )
          <> ( do
                 let by = targetedBy view (ObjectView.object o)
                 Monad.guard (not (Foldable.null by))
                 [Text.pack "targeted by " <> Wording.listing by]
             )
          <> fmap (Text.pack . fst) (marked naming o)
          <> fmap (Text.pack . snd) (chosen naming view o)
          <> fmap snd (linked view o)
          <> (Monad.guard (ObjectView.damage o > 0) *> [Text.pack (show (ObjectView.damage o) <> " damage")])
          <> fmap (uncurry (flip Wording.counters)) (badgedCounters o)
      corner = foldMap (\l -> [Text.pack ("loyalty " <> l)]) (loyaltyNow o) <> foldMap (\d -> [Text.pack ("defense " <> d)]) (defenseNow o)
      action
        | Foldable.elem "playable" (marks cue) = [Text.pack "you can play or use it"]
        | Foldable.elem "auto-next" (marks cue) = [Text.pack "can be chosen, and paying automatically taps it next"]
        | Foldable.elem "focused" (marks cue) = [Text.pack "blocking with it: choose the attacker it blocks"]
        | Foldable.elem "chosen" (marks cue) = [Text.pack "chosen"]
        | Foldable.elem "choosable" (marks cue) = [Text.pack "can be chosen"]
        | Foldable.elem remembered (marks cue) = [Text.pack "Seen earlier"]
        | otherwise = []
      typed =
        (Monad.guard (isLegendary o) *> [Text.pack "legendary"])
          <> [typeLine o]
      kind = case tileKeywords o of
        [] -> typed
        words' -> typed <> [Text.intercalate (Text.pack ", ") words']
   in Text.intercalate (Text.pack ", ") ([Wording.nameOf view o] <> kind <> pt <> corner <> doing <> action)

tapped :: ObjectView.ObjectView -> [String]
tapped o = Monad.guard (ObjectView.tapped o == TapState.Tapped) *> ["tapped"]

-- | The colour class: one per colour, "multi" for two or more, and for
-- none "land" or "colorless"; of the object now, or of a face as printed
-- (CR 105.2, 202.2), which devoid makes colorless (CR 702.114a).
colour :: Source -> String
colour source =
  let (colours, land) = case source of
        MkLive o -> (foldMap (Set.toList . ProjectedCharacteristics.colors) (ObjectView.characteristics o), Wording.isA CardType.Land o)
        MkPrinted f ->
          ( if Projection.View.definesColorless (\keyword -> Map.member keyword (Face.keywords f)) then [] else Set.toList (Projection.View.printedColorsOf f),
            Set.member CardType.Land (TypeLine.types (Face.typeLine f))
          )
   in case colours of
        [c] -> "c-" <> letter c
        [] | land -> "c-land"
        [] -> "c-none"
        _ -> "c-multi"

-- | A colour's mana symbol letter (CR 107.4).
letterUpper :: Color.Color -> String
letterUpper c = fmap Char.toUpper (letter c)

letter :: Color.Color -> String
letter c = case c of
  Color.White -> "w"
  Color.Blue -> "u"
  Color.Black -> "b"
  Color.Red -> "r"
  Color.Green -> "g"
  Color.Gold -> "gold"
  Color.Pink -> "pink"

-- | CR 205.4d: whether the object is legendary, so subject to the legend rule.
isLegendary :: ObjectView.ObjectView -> Bool
isLegendary = Foldable.any (Set.member (Supertype.Listed ListedSupertype.Legendary) . ProjectedCharacteristics.supertypes) . ObjectView.characteristics

-- | A crown ahead of a legendary tile's type line, which leaves out the
-- supertype (CR 205.4d).
legendMark :: ObjectView.ObjectView -> [Html.Html msg]
legendMark o = Monad.guard (isLegendary o) *> [Element.el "span" ["legend"] [Element.attr "title" (Text.pack "Legendary (CR 205.4d)")] [Icon.icon [] Icon.MkCrown]]

-- | The type line, short: subtypes where there are any, else card types.
typeLine :: ObjectView.ObjectView -> Text.Text
typeLine o = case ObjectView.ability o of
  Just _ -> Text.pack "Ability"
  Nothing -> case ObjectView.characteristics o of
    Nothing -> Text.pack "Face down"
    Just c ->
      let subtypes = subtypeWords c
          (shown, held) = shownSubtypes c
          types = fmap Oracle.Filter.cardTypeWord (Set.toList (ProjectedCharacteristics.cardTypes c))
       in -- A basic land's subtype is its name, so its card types say more;
          -- an object with no types is an emblem (CR 114.3).
          if Foldable.null subtypes && Foldable.null types then Text.pack "Emblem" else if Foldable.null subtypes || Set.member (CardName.MkCardName (Text.unwords subtypes)) (ProjectedCharacteristics.names c) then Text.unwords types else Text.unwords (shown <> heldCount held)

-- | The subtypes `c` gives the object, in printed order (Subtype.inPrintedOrder).
subtypeWords :: ProjectedCharacteristics.ProjectedCharacteristics -> [Text.Text]
subtypeWords c = fmap Subtype.subtypeWord (Subtype.inPrintedOrder c)

-- | The most subtypes a type line spells out.
subtypeLimit :: Int
subtypeLimit = 5

-- | The subtypes a type line spells out, and those it holds back past
-- subtypeLimit, which a changeling's every creature type (CR 702.73a) runs
-- to: a count on the tile, a disclosure on the sheet.
shownSubtypes :: ProjectedCharacteristics.ProjectedCharacteristics -> ([Text.Text], [Text.Text])
shownSubtypes c =
  let subtypes = subtypeWords c
   in if Foldable.length subtypes > subtypeLimit then splitAt (subtypeLimit - 1) subtypes else (subtypes, [])

-- | How many subtypes a type line holds back, as its last word.
heldCount :: [Text.Text] -> [Text.Text]
heldCount held = Monad.guard (not (Foldable.null held)) *> [Text.pack ("+" <> show (Foldable.length held) <> " more")]

-- | Damage marked and counters, each a small badge.
badges :: ObjectView.ObjectView -> [Html.Html msg]
badges o =
  (Monad.guard (ObjectView.damage o > 0) *> [Element.el "span" ["badge", "damage"] [Element.attr "title" (Text.pack "Damage")] [Element.string (show (ObjectView.damage o) <> " dmg")]])
    <> fmap (\(kind, n) -> Element.el "span" ["badge", "counter"] [] [Element.text (Text.pack (show n <> " ") <> Wording.counterName kind)]) (badgedCounters o)

-- | The counters on the object but those the corner shows (stats).
badgedCounters :: ObjectView.ObjectView -> [(CounterKind.CounterKind Keyword.Keyword, Natural.Natural)]
badgedCounters o =
  let cornered kind = case kind of
        CounterKind.Loyalty -> Maybe.isJust (loyaltyNow o)
        CounterKind.Defense -> Maybe.isJust (defenseNow o)
        _ -> False
   in filter (\(kind, n) -> n > 0 && not (cornered kind)) (Map.toList (ObjectView.counters o))

-- | The object's loyalty: on the battlefield its counters (CR 306.5c), not
-- the printed number.
loyaltyNow :: ObjectView.ObjectView -> Maybe String
loyaltyNow o =
  let literal l = case l of
        Loyalty.Literal n -> show n
        Loyalty.Variable -> "X"
        Loyalty.Star -> "*"
   in fmap (\l -> maybe (literal l) show (Map.lookup CounterKind.Loyalty (ObjectView.counters o))) (ObjectView.characteristics o >>= ProjectedCharacteristics.loyalty)

-- | The object's defense, likewise its counters on the battlefield (CR
-- 310.4c).
defenseNow :: ObjectView.ObjectView -> Maybe String
defenseNow o = fmap (\d -> maybe (show (Defense.unwrap d)) show (Map.lookup CounterKind.Defense (ObjectView.counters o))) (ObjectView.characteristics o >>= ProjectedCharacteristics.defense)

-- | Power and toughness, loyalty or defense, as printed in the corner; a
-- noncreature permanent's printed power and toughness muted (CR 208.3).
stats :: ObjectView.ObjectView -> [Html.Html msg]
stats o = case ObjectView.characteristics o of
  Nothing -> []
  Just c ->
    let -- Raised or lowered from its base power and toughness (CR 208.4b) by
        -- counters and effects.
        printedPT = (,) <$> ProjectedCharacteristics.basePower c <*> ProjectedCharacteristics.baseToughness c
        base = foldMap (\(bp, bt) -> ", base " <> show bp <> "/" <> show bt) printedPT
        change p t = case printedPT of
          Just (bp, bt)
            | (p, t) == (bp, bt) -> []
            | p >= bp && t >= bt -> ["up"]
            | p <= bp && t <= bt -> ["down"]
            | otherwise -> ["mixed"]
          Nothing -> []
     in foldMap (\(p, t) -> [Element.el "span" (["pt"] <> change p t) [Element.attr "title" (Text.pack ("Power and toughness" <> base))] [Element.string (show p <> "/" <> show t)]]) ((,) <$> ProjectedCharacteristics.power c <*> ProjectedCharacteristics.toughness c)
          <> foldMap (\(p, t) -> [Element.el "span" ["pt", "printed"] [Element.attr "title" (Text.pack "Printed power and toughness: it has none until it's a creature")] [Element.string (show p <> "/" <> show t)]]) (ObjectView.printedPowerToughness o)
          <> foldMap (\l -> [Element.el "span" ["pt", "loyalty"] [Element.attr "title" (Text.pack "Loyalty")] [Element.string l]]) (loyaltyNow o)
          <> foldMap (\d -> [Element.el "span" ["pt", "defense"] [Element.attr "title" (Text.pack "Defense")] [Element.string d]]) (defenseNow o)

-- | The faces the seat may read the object by (Wording.cardNames), a side
-- each, those it shows first; then the cards merged under it
-- (ObjectView.merged); or why the card data could not say. Rendered, the
-- faces the object has say what its abilities are now (wording), as one side
-- where it has several and their abilities differ from what they print; every
-- other face says what its own card data does. Last, its physical cards'
-- faces, saying what `texts` has printed on them (printedSides). A name another
-- card has too is read off the object's own physical card where that is a
-- variant (Card.variant).
sidesOf :: Printed.Texts -> Catalog.Catalog e -> ObjectView.ObjectView -> Either e [Side.Side]
sidesOf texts catalog o = do
  let names = Wording.cardNames o
  variants <- fmap (filter (Maybe.isJust . Card.variant) . Maybe.catMaybes) (traverse (Catalog.cardNamed catalog . PrintedCard.name) (Foldable.toList (ObjectView.printed o)))
  looked <- traverse (\n -> maybe (Catalog.cardNamed catalog n) (Right . Just) (Foldable.find (Maybe.isJust . Engine.Card.faceNamed n) variants)) (Set.toList names)
  physical <- traverse (printedSides texts catalog) (Foldable.toList (ObjectView.printed o))
  under <- traverse (traverse (\n -> fmap ((,) n) (Catalog.cardNamed catalog n))) (Foldable.toList (ObjectView.merged o))
  -- Every face printed on the card, those it shows first: a double-faced
  -- card's other face, a flip card's other half and an adventure are on the
  -- card for anyone who sees it to read. A copy of one half of a Room has no
  -- other door (CR 709.5b).
  let every = filter (\f -> Foldable.all (== Face.name f) lone) (Foldable.concatMap (Foldable.toList . Card.faces) (ListUtils.nubOrd (Maybe.catMaybes looked)))
      lone = case fmap (\card -> (Card.layout card, Card.faces card)) room of
        Just (Layout.Room (Just _), half :| _) -> Just (Face.name half)
        _ -> Nothing
      (shown, others) = List.partition (\f -> Set.member (Face.name f) names) every
      faces = shown <> others
      -- The characteristics the names came from (Wording.cardNames), and
      -- ownEffects is beside whichever they are.
      now = Foldable.asum [ObjectView.face o, ObjectView.characteristics o]
      -- The faces it shows whose characteristics it has, by their names: a
      -- split card's halves off the stack (CR 709.4), the half cast (CR
      -- 709.3b), a Room's unlocked doors (CR 709.5); and those together.
      had = filter (\f -> Foldable.any (Set.member (Face.name f) . ProjectedCharacteristics.names) now) shown
      own = ObjectView.ownEffects o
      room = ProjectedCharacteristics.halves =<< now
      -- On the battlefield, where a Room has its designations (CR 709.5c): a
      -- door unlocked, or no name, which a Room has nowhere else (CR 709.3b,
      -- 709.4).
      placed = not (Set.null (ObjectView.unlockedHalves o)) || Foldable.null had
      locked f = placed && Foldable.any (Foldable.any (\x -> Set.notMember x (ObjectView.unlockedHalves o)) . Engine.Card.halfPositionOf (Face.name f)) room
      whole = case (now, had) of
        (Just c, one : more@(_ : _)) -> Just (wordingOf own c (one :| more))
        -- A Room with no door unlocked has neither door's rules text (CR 709.5).
        (Just c, []) | Just card <- room, placed -> Just (wording own c (Engine.Card.roomFace Set.empty card))
        _ -> Nothing
      standing f
        | locked f = Side.MkLocked
        | Set.member (Face.name f) names || Foldable.null shown = Side.MkCurrent
        | otherwise = Side.MkOther
      side f = printedSide (CardName.unwrap (Face.name f)) (standing f) [f]
      single f = case (now, had) of
        (Just c, [one]) | Face.name one == Face.name f -> opened (wording own c f) (side f)
        _ -> side f
      faced = case whole of
        Just how
          | changed how ->
              -- Rendered, the faces it has say their abilities once, as one side
              -- beside the rest; the Oracle text stays each face's.
              let together =
                    opened how $
                      Side.MkSide
                        { Side.name = Text.intercalate (Text.pack " // ") (fmap (CardName.unwrap . Face.name) had),
                          Side.face = Nothing,
                          Side.standing = Side.MkCurrent,
                          Side.oracle = Nothing,
                          Side.rendered = Nothing,
                          Side.printed = Nothing,
                          Side.printing = Nothing,
                          Side.rarity = Nothing,
                          Side.opening = Side.MkOracle,
                          Side.whole = True,
                          Side.outOfDate = False
                        }
                  apart f = if Foldable.elem f had then (side f) {Side.rendered = Nothing, Side.opening = Side.opening together} else side f
               in case fmap apart faces of
                    -- The note is on the Oracle text, which `together` lacks.
                    first : rest -> together {Side.outOfDate = False} : first {Side.outOfDate = Side.outOfDate together} : rest
                    [] -> [together]
        _ -> fmap single faces
      -- A merged card's face it shows (CR 731.2), as its card data has it.
      merged component = case component of
        Just (n, card) -> printedSide (CardName.unwrap n) Side.MkMerged (filter ((== n) . Face.name) (foldMap (Foldable.toList . Card.faces) card))
        Nothing -> printedSide (Text.pack "A face-down card") Side.MkMerged []
      -- Over merged cards that have Oracle text, it keeps its place without any.
      bare = fmap (\x -> if Foldable.null under then x else x {Side.oracle = Just []}) (unprinted (foldMap abilityLines now))
  pure ((if Foldable.null faces then bare else faced) <> fmap merged under <> Foldable.concat physical)

-- | A physical card's faces, a side each, in the printed view alone: a Clone
-- copying Serra Angel is still Clone's cardboard (CR 707.2).
printedSides :: Printed.Texts -> Catalog.Catalog e -> PrintedCard.PrintedCard -> Either e [Side.Side]
printedSides texts catalog physical = do
  card <- Catalog.cardNamed catalog (PrintedCard.name physical)
  let identity = PrintedCard.identity physical
      faces = maybe [Nothing] (fmap Just . Foldable.toList . Card.faces) card
      side face text =
        Side.MkSide
          { Side.name = CardName.unwrap (maybe (PrintedCard.name physical) Face.name face),
            Side.face = face,
            Side.standing = Side.MkOnCard,
            Side.oracle = Nothing,
            Side.rendered = Nothing,
            Side.printed = Just text,
            Side.printing = Just identity,
            Side.rarity = Catalog.rarityOf catalog identity,
            Side.opening = Side.MkOracle,
            Side.whole = True,
            Side.outOfDate = False
          }
  pure (zipWith side faces (Printed.linesOf texts identity (Foldable.length faces)))

-- | The faces of a card known by its name alone, a side each, as its card
-- data has them; its name where the card data has no such card.
namedSides :: (CardName.CardName -> Either e (Maybe Card.Card)) -> CardName.CardName -> Either e [Side.Side]
namedSides lookUp name = do
  card <- lookUp name
  pure $ case foldMap (Foldable.toList . Card.faces) card of
    [] -> [printedSide (CardName.unwrap name) Side.MkOnCard []]
    faces -> fmap (\f -> printedSide (CardName.unwrap (Face.name f)) Side.MkOnCard [f]) faces

-- | A side reading these faces, each as its own card data has it: its Oracle
-- text, or that data rendered.
printedSide :: Text.Text -> Side.Standing -> [Face.Face Card.Card] -> Side.Side
printedSide name standing faces =
  let renderings = fmap (\f -> rendering False (printedMana f) f) faces
   in Side.MkSide
        { Side.name = name,
          Side.face = Maybe.listToMaybe faces,
          Side.standing = standing,
          Side.oracle = Just (Foldable.concatMap printed faces),
          Side.rendered = Just (Foldable.concatMap unsaid renderings),
          Side.printed = Nothing,
          Side.printing = Nothing,
          Side.rarity = Nothing,
          Side.opening = Side.MkOracle,
          Side.whole = Foldable.all complete renderings,
          Side.outOfDate = False
        }

-- | The side saying, rendered, what this wording does, and opening on it
-- where the abilities differ and the renderer words every one.
opened :: Wording -> Side.Side -> Side.Side
opened how x =
  let whole = complete (abilities how)
   in x
        { Side.rendered = Just ((if changed how then said else unsaid) (abilities how)),
          Side.whole = whole,
          Side.opening = if changed how && whole then Side.MkRendered else Side.MkOracle,
          Side.outOfDate = changed how && not whole
        }

-- | The sides' text as lines, each in the view it opens in
-- (Side.opening), under the note where that may be out of date (Side.outOfDate);
-- a side's name heads its own where there are several, with how it stands where
-- it is not current.
flatten :: [Side.Side] -> [Text.Text]
flatten xs =
  let suffix x = case Side.standing x of
        Side.MkCurrent -> ""
        Side.MkOther -> " (other face)"
        Side.MkLocked -> " (locked)"
        Side.MkMerged -> " (merged under it)"
        Side.MkOnCard -> " (as printed)"
      heading x = Monad.guard (not (Text.null (Side.name x))) *> [Side.name x <> Text.pack (suffix x <> ":")]
      body (x, text) = (Monad.guard (Side.outOfDate x) *> [outOfDate]) <> text
   in case Maybe.mapMaybe (\x -> fmap ((,) x) (Side.textIn (Side.opening x) x)) xs of
        [one] -> body one
        several -> Foldable.concatMap (\one -> heading (fst one) <> body one) several

-- | What the faces the seat may read the object by (sidesOf) say, a line
-- each: their Oracle text, or the renderer's wording where their abilities
-- have changed.
oracle :: (CardName.CardName -> Either e (Maybe Card.Card)) -> ObjectView.ObjectView -> Either e [Text.Text]
oracle lookUp o = fmap flatten (sidesOf Printed.MkComing (Catalog.MkCatalog {Catalog.cardNamed = lookUp, Catalog.rarityOf = const Nothing}) o)

-- | A face's printed Oracle text, a line each.
printed :: Face.Face Card.Card -> [Text.Text]
printed = foldMap Text.lines . Face.oracleText

-- | Abilities as the renderer words them.
data Rendering = MkRendering
  { -- | Those it words, a line each.
    phrases :: [Text.Text],
    -- | Whether it words every one.
    complete :: Bool
  }
  deriving (Eq, Show)

-- | What rendered abilities (CR 113.1a) say, under a note where the renderer
-- can't word one.
said :: Rendering -> [Text.Text]
said r
  -- Not implemented: wording an ability the renderer can't, which the note
  -- stands for (#8955).
  | not (complete r) = phrases r <> [Text.pack "It has abilities this can't word yet."]
  | Foldable.null (phrases r) = [Text.pack "It has no abilities."]
  | otherwise = phrases r

-- | 'said' of a face as printed: nothing where it has no abilities.
unsaid :: Rendering -> [Text.Text]
unsaid r = if complete r && Foldable.null (phrases r) then [] else said r

-- | A face's abilities rendered, with these intrinsic mana abilities (CR
-- 305.6); incomplete where it has `more` that no face field holds.
rendering :: Bool -> [ManaType.ManaType] -> Face.Face Card.Card -> Rendering
rendering more intrinsic face =
  let lines' = Oracle.faceAbilities face
      mana t = Text.pack "({T}: Add {" <> Oracle.Cost.manaType t <> Text.pack "}.)"
   in MkRendering {phrases = Foldable.concatMap (take 1) lines' <> fmap mana intrinsic, complete = not (more || Foldable.any Foldable.null lines')}

-- | The intrinsic mana abilities of a face's basic land types (CR 305.6).
printedMana :: Face.Face Card.Card -> [ManaType.ManaType]
printedMana face =
  let line = Face.typeLine face
   in Subtype.intrinsicMana (TypeLine.types line) (Set.fromList (TypeLine.subtypes line))

-- | The note over Oracle text the object's abilities have left behind
-- (Side.outOfDate).
outOfDate :: Text.Text
outOfDate = Text.pack "Its abilities have changed; this text may be out of date."

-- | wording of the faces an object has together, combined as CR 709.4 and
-- 709.5 combine them (Parun.Engine.Card.foldSplit). The combined view keeps
-- the first face's spell alone (CR 709.3b), so a later face's spell abilities
-- can't be worded from it.
wordingOf :: Maybe ProjectedCharacteristics.ProjectedCharacteristics -> ProjectedCharacteristics.ProjectedCharacteristics -> NonEmpty.NonEmpty (Face.Face Card.Card) -> Wording
wordingOf own c faces =
  let how = wording own c (Engine.Card.foldSplit faces)
      dropped = Foldable.any ((/= Face.defaultSpell) . Face.spell) (NonEmpty.tail faces)
   in how {abilities = (abilities how) {complete = complete (abilities how) && not dropped}}

-- | How a face's text stands to the object's abilities now.
data Wording = MkWording
  { -- | Whether they differ from the face's printed abilities.
    changed :: Bool,
    -- | The abilities now.
    abilities :: Rendering
  }
  deriving (Eq, Show)

-- | Whether the abilities `c` gives the object are what its face says,
-- compared as card data (current) together with CR 305.6's intrinsic mana
-- abilities, and what the renderer words them as. What the face says
-- is the object under its own static abilities alone (ObjectView.ownEffects,
-- `own`), where one applies to it or it is merged: a Sliver's grant to itself
-- is its printed text, as Gobhobbler Rats' "as long as you have no cards in
-- hand" is, and a mutated permanent's abilities from under it its cards' (CR
-- 702.140e).
wording :: Maybe ProjectedCharacteristics.ProjectedCharacteristics -> ProjectedCharacteristics.ProjectedCharacteristics -> Face.Face Card.Card -> Wording
wording own c face =
  let present = current c face
      intrinsicNow = Subtype.intrinsicManaOf c
      baseline = maybe face (\x -> current x face) own
      intrinsicBaseline = maybe (printedMana face) Subtype.intrinsicManaOf own
      -- What `current` leaves out.
      extras p = (ProjectedCharacteristics.lentKeywords p, ProjectedCharacteristics.grantedSpendManaAsThough p, ProjectedCharacteristics.characteristicPT p)
      -- What no face field holds.
      unheld =
        not (Foldable.null (ProjectedCharacteristics.lentKeywords c))
          || not (Foldable.null (ProjectedCharacteristics.grantedSpendManaAsThough c))
          -- A characteristic-defining P/T other than the printed one, which
          -- the projection holds with its star already substituted.
          || maybe False (\pt -> Just pt /= Projection.View.seedCharacteristicPT face) (ProjectedCharacteristics.characteristicPT c)
   in MkWording
        { changed = not (present == baseline && intrinsicNow == intrinsicBaseline && extras c == maybe (mempty, mempty, Projection.View.seedCharacteristicPT face) extras own),
          abilities = rendering unheld intrinsicNow present
        }

-- | The face with the abilities `c` gives the object written over its own
-- (CR 613.1f): the lists the layers write as they stand, the lists no layer
-- writes gone under a layer-6 wipe (ProjectedCharacteristics.lostAbilities),
-- and the grants beside them.
current :: ProjectedCharacteristics.ProjectedCharacteristics -> Face.Face Card.Card -> Face.Face Card.Card
current c face =
  let lost = Set.member AbilityKind.NonManaAbility (ProjectedCharacteristics.lostAbilities c)
      kept :: (Monoid a) => a -> a
      kept xs = if lost then mempty else xs
   in Face.withRuleAbilities
        (kept (ProjectedCharacteristics.ruleAbilities c) <> ProjectedCharacteristics.grantedRuleAbilities c <> ProjectedCharacteristics.storedRuleAbilities c)
        face
          { Face.keywords = ProjectedCharacteristics.keywords c,
            -- Any other characteristic-defining P/T is unworded (wording).
            Face.characteristicPT = if ProjectedCharacteristics.characteristicPT c == Projection.View.seedCharacteristicPT face then Face.characteristicPT face else Nothing,
            Face.characteristicColors = ProjectedCharacteristics.characteristicColors c,
            Face.staticAbilities = kept (ProjectedCharacteristics.staticAbilities c) <> fmap snd (ProjectedCharacteristics.grantedStaticAbilities c) <> ProjectedCharacteristics.storedStaticAbilities c,
            Face.playerAbilities = kept (ProjectedCharacteristics.playerAbilities c) <> fmap snd (ProjectedCharacteristics.grantedPlayerAbilities c),
            Face.specialActions = kept (ProjectedCharacteristics.specialActions c),
            Face.spell = ProjectedCharacteristics.spell c,
            Face.activatedAbilities = ProjectedCharacteristics.activatedAbilities c,
            Face.replacementEffects = ProjectedCharacteristics.replacementEffects c,
            Face.triggeredAbilities = ProjectedCharacteristics.triggeredAbilities c,
            Face.delayedAbilities = ProjectedCharacteristics.delayedAbilities c,
            Face.enchant = ProjectedCharacteristics.enchant c,
            Face.castingPermissions = ProjectedCharacteristics.castingPermissions c,
            Face.counterability = ProjectedCharacteristics.counterability c,
            Face.copyability = ProjectedCharacteristics.copyability c,
            Face.castingCosts =
              kept (ProjectedCharacteristics.castingCosts c)
                <> CastingCosts.none
                  { CastingCosts.alternativeCosts = ProjectedCharacteristics.grantedAlternativeCosts c,
                    CastingCosts.costReductions = ProjectedCharacteristics.grantedCostReductions c
                  },
            Face.castingRestrictions = kept (ProjectedCharacteristics.castingRestrictions c)
          }

-- | What an object no card data prints says, an emblem's abilities (CR
-- 114.3) say: each the renderer words, and a note when it can't word one.
abilityLines :: ProjectedCharacteristics.ProjectedCharacteristics -> [Text.Text]
abilityLines c =
  let self = CardName.MkCardName (Wording.selfName (ProjectedCharacteristics.names c))
      bare = Oracle.Face.bare self Nothing Nothing Set.empty TypeLine.empty Nothing Nothing Map.empty
      r = rendering False [] (current c bare)
   in if complete r then phrases r else said r

-- | What the sheet shows of the object it reads, or of whatever else names a
-- card.
data Reading object = MkReading
  { object :: object,
    -- | Its faces, a side each (sidesOf), or why the card data can't say.
    sides :: [Side.Side],
    -- | Opened by a tap, rather than previewed under a resting pointer.
    pinned :: Bool,
    -- | The view the reader picked for every side, until the sheet closes;
    -- Nothing for the one it opens on (viewOf).
    choice :: Maybe Side.View
  }
  deriving (Eq, Show)

-- | The view the sheet shows: the one picked, while a side has it; else
-- rendered, where the renderer words every ability or a side's have changed
-- and it words those, or no side has Oracle text; else the Oracle text.
viewOf :: Reading object -> Side.View
viewOf reading =
  let xs = sides reading
      worded = filter (Maybe.isJust . Side.rendered) xs
      opens = Foldable.elem Side.MkRendered (fmap Side.opening xs) || (not (Foldable.null worded) && Foldable.all Side.whole worded)
   in Maybe.fromMaybe (if opens then Side.MkRendered else Side.MkOracle) (Monad.mfilter (\v -> Foldable.any (Maybe.isJust . Side.textIn v) xs) (choice reading))

-- | The views worth switching between: the one shown, and each a side has a
-- text in that says something, and other than those before it.
views :: Side.View -> [Side.Side] -> [Side.View]
views shown xs =
  let texts v = List.sort (Maybe.mapMaybe (\x -> fmap (wordsOf (maybe TypeLine.empty Face.typeLine (Side.face x)) (Side.name x)) (Side.textIn v x)) xs)
      told = fmap (\v -> (v, texts v)) [minBound .. maxBound]
      differs (v, t) = v == shown || (Foldable.any (/= ([], [])) t && Foldable.notElem t (fmap snd (takeWhile ((/= v) . fst) told)))
   in fmap fst (filter differs told)

-- | A text as the switcher compares it: what the Oracle check compares
-- (Normalise.normalise), and its reminder text, which the renderer leaves out.
wordsOf :: TypeLine.TypeLine -> Text.Text -> [Text.Text] -> ([Text.Text], [Text.Text])
wordsOf line name texts =
  let text = Text.unlines texts
      aside = filter (not . Text.null) . fmap (Text.toLower . Text.strip . snd) . filter fst $ Text.Extra.reminders text
   in (Normalise.normalise line (CardName.MkCardName name) text, List.sort aside)

-- | The control under a sheet's text, a button for each view worth switching
-- to (views), the one shown pressed; none where there is but one.
switcher :: (Side.View -> msg) -> Side.View -> [Side.Side] -> [Html.Html msg]
switcher switch shown xs =
  let label v = case v of
        Side.MkOracle -> ("Oracle", "The card's Oracle text, which no effect changes")
        Side.MkRendered -> ("Rendered", "The abilities it has now, as Parun words them")
        Side.MkPrinted -> ("Printed", "The words printed on this printing of the card")
      option v =
        let on = v == shown
            (name, tip) = label v
         in Element.el
              "button"
              (Monad.guard on *> ["on"])
              [Element.attr "type" (Text.pack "button"), Element.attr "title" (Text.pack tip), Element.attr "aria-pressed" (Text.pack (if on then "true" else "false")), Element.on "click" (switch v)]
              [Element.string name]
      offered = views shown xs
   in Monad.guard (Foldable.length offered > 1)
        *> [Element.el "div" ["views"] [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack "Text shown")] (fmap option offered)]

-- | The one side of an object no card data prints, saying these lines: an
-- emblem's abilities (abilityLines), or why the card data could not say. It
-- has no Oracle text to switch to.
unprinted :: [Text.Text] -> [Side.Side]
unprinted xs = [Side.MkSide {Side.name = Text.empty, Side.face = Nothing, Side.standing = Side.MkCurrent, Side.oracle = Nothing, Side.rendered = Just xs, Side.printed = Nothing, Side.printing = Nothing, Side.rarity = Nothing, Side.opening = Side.MkRendered, Side.whole = True, Side.outOfDate = False}]

-- | Where the sheet reads a face's characteristics: the object as it is now
-- (its projection), or a face as printed.
data Source
  = MkLive ObjectView.ObjectView
  | MkPrinted (Face.Face Card.Card)
  deriving (Eq, Show)

-- | The sheet a tapped tile opens, or, with no object, a card known by its
-- name alone ('namedSides'), as printed: each of the object's faces as a card of
-- its own (sidesOf), side by side where they fit, then these buttons, the
-- seat's options for it. The one face it has now is the object large, its
-- full type line, status and Oracle text; an ability's text as `texts` words
-- it (quoted). Every other face is as printed. A tapped sheet's text has a
-- control under it (switcher), each of its buttons sending what `switch` makes.
sheet :: Naming.Naming -> Map.Map ObjectId.ObjectId [Text.Text] -> PlayerView.PlayerView -> Maybe ObjectView.ObjectView -> Reading object -> [Html.Html msg] -> (Side.View -> msg) -> msg -> Html.Html msg
sheet naming texts view o reading actions switch close =
  let shown = viewOf reading
      given = case filter (Maybe.isJust . Side.textIn shown) (sides reading) of
        [] -> unprinted []
        xs -> xs
      currents = filter ((== Side.MkCurrent) . Side.standing) given
      -- The side the object's status, counters and stats go on: the one it
      -- has now, the first where it has several, else the first.
      live = maybe 0 fst (Foldable.find ((== Side.MkCurrent) . Side.standing . snd) (zip [0 :: Integer ..] given))
      -- The one face it has now is read off the projection, as the tile is.
      sourceOf x
        | Just object' <- o, Side.standing x == Side.MkCurrent, Foldable.length currents == 1 = Just (MkLive object')
        | otherwise = fmap MkPrinted (Side.face x)
      ending =
        ( do
            Monad.guard (pinned reading)
            Monad.guard (not (Foldable.null actions))
            [Element.el "div" ["sheet-actions"] [] actions]
        )
          <> (Monad.guard (pinned reading) *> [Element.button ["close"] close [Element.el "span" ["sr-only"] [] [Element.string "Close"]]])
      labelled x = Element.el "p" ["face-label"] [] [Element.string (standingWord (Side.standing x))]
      note = Monad.guard (shown == Side.MkOracle && Foldable.any Side.outOfDate (sides reading)) *> [Element.el "p" ["out-of-date"] [] [Element.text outOfDate]]
      control = Monad.guard (pinned reading) *> switcher switch shown (sides reading)
      card over under i x =
        let source = sourceOf x
            lively = Monad.guard (i == live) *> o
         in sideHeader view source x
              <> ( do
                     object' <- Maybe.maybeToList lively
                     fmap (Element.el "p" ["status"] [] . Mana.rich) (status (shown == Side.MkRendered && Side.whole x && maybe False (not . Foldable.null) (Side.rendered x)) naming texts view object')
                 )
              <> over
              <> ( do
                     Monad.guard (shown == Side.MkPrinted)
                     identity <- Maybe.maybeToList (Side.printing x)
                     [ Element.el "p" ["printing"] [] $
                         Element.el "span" [] [Element.attr "title" (Text.pack "Set code and collector number")] [Element.text (PrintingIdentity.set identity <> Text.singleton ' ' <> PrintingIdentity.number identity)]
                           : foldMap (\rarity -> Element.string " " : Web.Rarity.mark (Just rarity)) (Side.rarity x)
                       ]
                 )
              <> ( do
                     text <- Maybe.maybeToList (Side.textIn shown x)
                     Monad.guard (not (Foldable.null text))
                     [Element.el "div" ["oracle"] [] (Mana.oracle (if pinned reading then Mana.MkEach else Mana.MkHeld) [] text)]
                 )
              <> under
              <> ( let corner = foldMap badges lively <> maybe (foldMap printedStats (Side.face x)) stats (Monad.guard (shown /= Side.MkPrinted) *> lively)
                    in Monad.guard (not (Foldable.null corner)) *> [Element.el "div" ["stats-row"] [] corner]
                 )
      colourOf x = maybe "c-none" colour (sourceOf x)
   in Element.el
        "div"
        ["sheet-backdrop", if pinned reading then "" else "peek"]
        (if pinned reading then [Element.attr "role" (Text.pack "dialog"), Element.attr "aria-modal" (Text.pack "true"), Element.attr "aria-label" (Text.pack "Card")] else [Element.attr "aria-hidden" (Text.pack "true")])
        $ ( do
              Monad.guard (pinned reading)
              [Element.button ["scrim"] close [Element.el "span" ["sr-only"] [] [Element.string "Close"]]]
          )
          <> [ case given of
                 [one] -> Element.el "section" ["sheet", colourOf one] [] (card note control 0 one <> ending)
                 _ ->
                   Element.el
                     "section"
                     ["sheet", "faced", maybe "c-none" colourOf (lookup live (zip [0 ..] given))]
                     []
                     ( note
                         <> [Element.el "div" ["faces"] [] (zipWith (\i x -> Element.el "article" (["face", colourOf x] <> (Monad.guard (Side.standing x == Side.MkCurrent) *> ["current"])) [] (labelled x : card [] [] i x)) [0 ..] given)]
                         <> control
                         <> ending
                     )
             ]

-- | What a face's label on the sheet says of how it stands.
standingWord :: Side.Standing -> String
standingWord x = case x of
  Side.MkCurrent -> "Current face"
  Side.MkOther -> "Other face"
  Side.MkLocked -> "Locked"
  Side.MkMerged -> "Merged under it"
  Side.MkOnCard -> "As printed"

-- | A face's name and cost, then its full type line: the object's now where
-- the face is read off it, else as printed; a face card data does not print
-- has its name alone.
sideHeader :: PlayerView.PlayerView -> Maybe Source -> Side.Side -> [Html.Html msg]
sideHeader view source x =
  let costOf s = case s of
        MkLive o -> ObjectView.characteristics o >>= ProjectedCharacteristics.manaCost
        MkPrinted f -> Face.manaCost f
      nameOf s = case s of
        MkLive o -> Wording.nameOf view o
        MkPrinted _ -> Side.name x
   in case source of
        Nothing -> [Element.el "header" [] [] [Element.el "h2" [] [] [Element.text (Side.name x)]]]
        Just s ->
          [ Element.el "header" [] [] $
              [Element.el "h2" [] [] [Element.text (nameOf s)]]
                <> foldMap (pure . Mana.cost) (costOf s),
            Element.el "div" ["type-line"] [] ([Element.text (fullType s)] <> heldBack s)
          ]

-- | A face's printed power and toughness, loyalty or defense, as its corner
-- prints them.
printedStats :: Face.Face Card.Card -> [Html.Html msg]
printedStats f =
  let number q = case q of
        Quantity.Literal n -> show n
        _ -> "*"
      loyalty l = case l of
        Loyalty.Literal n -> show n
        Loyalty.Variable -> "X"
        Loyalty.Star -> "*"
   in foldMap (\(p, t) -> [Element.el "span" ["pt"] [Element.attr "title" (Text.pack "Power and toughness")] [Element.string (number (Power.unwrap p) <> "/" <> number (Toughness.unwrap t))]]) ((,) <$> Face.power f <*> Face.toughness f)
        <> foldMap (\l -> [Element.el "span" ["pt", "loyalty"] [Element.attr "title" (Text.pack "Loyalty")] [Element.string (loyalty l)]]) (Face.loyalty f)
        <> foldMap (\d -> [Element.el "span" ["pt", "defense"] [Element.attr "title" (Text.pack "Defense")] [Element.string (show (Defense.unwrap d))]]) (Face.defense f)

-- | CR 313.6, 313.7: a vanguard card's hand and life modifiers, as its lower
-- corners print them.
vanguardStats :: Vanguard.Vanguard -> [Html.Html msg]
vanguardStats v =
  let stat title label n = Element.el "span" ["pt"] [Element.attr "title" (Text.pack title)] [Element.string (label <> " " <> (if n > 0 then "+" else "") <> show n)]
   in [stat "Hand modifier" "Hand" (Vanguard.handModifier v), stat "Life modifier" "Life" (Vanguard.lifeModifier v)]

-- | The full type line: supertypes, card types, a dash, then the subtypes
-- it spells out (shownSubtypes), of the object now or of a printed face.
fullType :: Source -> Text.Text
fullType source =
  let -- An object with no types is an emblem (CR 114.3).
      spelled supertypes types subtypes = if Foldable.null (supertypes <> types <> subtypes) then Text.pack "Emblem" else Text.unwords (supertypes <> types <> if Foldable.null subtypes then [] else Text.pack "\8212" : subtypes)
   in case source of
        MkPrinted f ->
          let printedLine = Face.typeLine f
           in spelled
                (fmap Oracle.Filter.supertypeWord (Set.toList (TypeLine.supertypes printedLine)))
                (fmap Oracle.Filter.cardTypeWord (Set.toList (TypeLine.types printedLine)))
                (fmap Subtype.subtypeWord (TypeLine.subtypes printedLine))
        MkLive o -> case (ObjectView.ability o, ObjectView.characteristics o) of
          (Just _, _) -> Text.pack "Ability on the stack"
          (Nothing, Nothing) -> Text.pack "Face-down card"
          (Nothing, Just c) ->
            spelled
              (fmap Oracle.Filter.supertypeWord (Set.toList (ProjectedCharacteristics.supertypes c)))
              (fmap Oracle.Filter.cardTypeWord (Set.toList (ProjectedCharacteristics.cardTypes c)))
              (fst (shownSubtypes c))

-- | The subtypes the full type line holds back (shownSubtypes), behind a
-- disclosure counting them; a printed face holds none back.
heldBack :: Source -> [Html.Html msg]
heldBack source = do
  MkLive o <- [source]
  Monad.guard (Maybe.isNothing (ObjectView.ability o))
  c <- Maybe.maybeToList (ObjectView.characteristics o)
  let held = snd (shownSubtypes c)
  Monad.guard (not (Foldable.null held))
  [Element.el "details" ["held-types"] [] [Element.el "summary" [] [] [Element.text (Text.unwords (heldCount held))], Element.text (Text.unwords held)]]

-- | What the tile cannot fit, its keywords only where the text shown does not
-- say them (`worded`): tapped, the band it attacks in (CR 702.22c), its designations and choices spelled
-- out, what it is attached to, the face-down pile it is in (CR 406.4), its
-- links (linked), what affects it (affected), the event that brings it back (awaited), what it was exiled
-- with before the game (CR 607.2n), what an ability says, the modes and X chosen
-- for a spell or ability and what it targets, divided how, and the card behind a face-down one.
status :: Bool -> Naming.Naming -> Map.Map ObjectId.ObjectId [Text.Text] -> PlayerView.PlayerView -> ObjectView.ObjectView -> [Text.Text]
status worded naming texts view o =
  (Monad.guard (ObjectView.tapped o == TapState.Tapped) *> [Text.pack "Tapped"])
    <> ( do
           Just target <- [Map.lookup (ObjectView.object o) (PlayerView.attackers view)]
           [Text.pack (snd (attackingWhat naming view target))]
       )
    <> ( do
           band <- filter (Set.member (ObjectView.object o)) (PlayerView.bands view)
           [Text.pack "In a band with " <> Wording.listing (fmap (Wording.named view) (Set.toList (Set.delete (ObjectView.object o) band)))]
       )
    <> ( do
           Monad.guard (Foldable.any (Set.member (ObjectView.object o)) (PlayerView.blockers view))
           [Text.pack "Blocking"]
       )
    <> ( do
           Monad.guard (ObjectView.summoningSick o)
           [Text.pack "Summoning sick: it can't attack or use {T} abilities until its controller's next turn"]
       )
    <> ( do
           let by = targetedBy view (ObjectView.object o)
           Monad.guard (not (Foldable.null by))
           [Text.pack "Targeted by " <> Wording.listing by]
       )
    <> fmap (\(_, tip) -> Text.pack tip) (marked naming o <> chosen naming view o)
    <> ( do
           Monad.guard (not worded && not (Foldable.null (keywords o)))
           [Text.pack "Keyword abilities: " <> Text.intercalate (Text.pack ", ") (keywords o)]
       )
    <> fmap (\r -> Text.pack "Attached to " <> Wording.recipientName naming view r) (Maybe.maybeToList (ObjectView.attachedTo o))
    <> fmap (\n -> Text.pack "In " <> Wording.faceDownPile n) (Maybe.maybeToList (ObjectView.faceDownPile o))
    <> fmap snd (linked view o)
    <> affected naming view o
    <> awaited naming view o
    <> fmap (\name -> Text.pack "Exiled before the game with cards named " <> CardName.unwrap name) (Maybe.maybeToList (ObjectView.exiledBeforeGame o))
    <> quoted texts view o
    <> moded texts view o
    <> fmap (\x -> Text.pack ("X is " <> show x)) (Maybe.maybeToList (ObjectView.announcedX o))
    <> targeting naming view o
    <> faceDown view o

-- | A stack entry's detail, alike for a spell and an ability: what it says
-- (a spell's text as `texts` holds it, else what its abilities say; an
-- ability's text), then the modes and X chosen for it, what it targets,
-- divided how, and the card
-- behind a face-down spell.
stackDetail :: Naming.Naming -> Map.Map ObjectId.ObjectId [Text.Text] -> PlayerView.PlayerView -> ObjectView.ObjectView -> [Text.Text]
stackDetail naming texts view o =
  ( case (ObjectView.ability o, Map.lookup (ObjectView.object o) texts) of
      (Just _, _) -> quoted texts view o
      (Nothing, Just t) | not (Foldable.null t) -> t
      _ -> foldMap abilityLines (ObjectView.characteristics o)
  )
    <> moded texts view o
    <> fmap (\x -> Text.pack ("X is " <> show x)) (Maybe.maybeToList (ObjectView.announcedX o))
    <> targeting naming view o
    <> faceDown view o

-- | The Oracle text (oracle) of each object the seat sees, by its object,
-- for a spell's stack entry (stackDetail) and for wording an ability as its
-- source's sheet does (asShown); empty where the card data can't say. Each
-- is worked out only when read.
written :: (CardName.CardName -> Either e (Maybe Card.Card)) -> PlayerView.PlayerView -> Map.Map ObjectId.ObjectId [Text.Text]
written lookUp view = fmap (Either.fromRight [] . oracle lookUp) (Wording.objects view)

-- | An ability of the object `source`, worded as the renderer words it, as
-- that object's text in `texts` (written) words it instead where a line of it
-- reads as the same ability (Normalise.normalise): a button or a stack entry
-- then says "This creature" where its card does.
asShown :: Map.Map ObjectId.ObjectId [Text.Text] -> PlayerView.PlayerView -> ObjectId.ObjectId -> Text.Text -> Text.Text
asShown texts view source rendered = Maybe.fromMaybe rendered $ do
  o <- Map.lookup source (Wording.objects view)
  lines' <- Map.lookup source texts
  let -- The characteristics the names came from (Wording.cardNames).
      typed = maybe TypeLine.empty (\c -> TypeLine.MkTypeLine (ProjectedCharacteristics.supertypes c) (ProjectedCharacteristics.cardTypes c) (Set.toList (ProjectedCharacteristics.subtypes c))) (Monad.mplus (ObjectView.face o) (ObjectView.characteristics o))
      alike name line = Normalise.normalise typed name line == Normalise.normalise typed name rendered
  Foldable.find (\line -> Foldable.any (\x -> alike x line) (Wording.cardNames o)) lines'

-- | An ability's text, quoted, as its source's text words it (asShown).
quoted :: Map.Map ObjectId.ObjectId [Text.Text] -> PlayerView.PlayerView -> ObjectView.ObjectView -> [Text.Text]
quoted texts view o =
  do
    a <- Maybe.maybeToList (ObjectView.ability o)
    t <- Maybe.maybeToList (Wording.abilityText view a)
    pure (Text.pack "\"" <> maybe t (\source -> asShown texts view source t) (AbilityView.source a) <> Text.pack "\"")

-- | CR 700.2: a line for each mode chosen for a spell or ability on the
-- stack: its text (Wording.modeText), else its bullet in the text `texts`
-- holds of the card printing it, else its number.
moded :: Map.Map ObjectId.ObjectId [Text.Text] -> PlayerView.PlayerView -> ObjectView.ObjectView -> [Text.Text]
moded texts view o =
  let printer = maybe (Just (ObjectView.object o)) AbilityView.source (ObjectView.ability o)
      bullet idx = do
        oid <- printer
        c <- Map.lookup oid (Wording.objects view) >>= ObjectView.characteristics
        text <- Map.lookup oid texts
        modal <- Wording.modalOf o
        PromptOffer.bulletOf (ProjectedCharacteristics.spell c : fmap ActivatedAbility.modal (ProjectedCharacteristics.activatedAbilities c) <> fmap TriggeredAbility.modal (ProjectedCharacteristics.triggeredAbilities c)) text idx modal
      worded idx = Maybe.fromMaybe (Wording.modeNumber idx) (Applicative.asum [Wording.modeText view o idx, bullet idx])
   in fmap (\idx -> Text.pack "Mode: " <> worded idx) (Foldable.toList (ObjectView.modes o))

targeting :: Naming.Naming -> PlayerView.PlayerView -> ObjectView.ObjectView -> [Text.Text]
targeting naming view o = Monad.guard (not (Foldable.null (ObjectView.targets o))) *> [Text.pack "Targeting " <> Wording.listing (Wording.targetNames naming view o)]

-- | CR 708.5: the card a face-down object the view shows is, which a seat
-- may look at.
faceDown :: PlayerView.PlayerView -> ObjectView.ObjectView -> [Text.Text]
faceDown view o = fmap (\f -> Text.pack (if Maybe.isJust (PlayerView.viewer view) then "Face down; you may look at it: " else "Face down: ") <> PromptOffer.namesText (ProjectedCharacteristics.names f)) (Maybe.maybeToList (ObjectView.face o))
