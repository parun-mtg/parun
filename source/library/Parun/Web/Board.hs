{-# LANGUAGE Safe #-}

-- | A seat's view of the game as a table: the turn and step, the other
-- seats across the top, the stack between, and the seat's own battlefield
-- and hand nearest it. Each permanent is a tile (Parun.Web.Card), its
-- attachments tucked behind it; graveyards, exile and the other seats'
-- hands open on a tap.
module Parun.Web.Board where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Oracle.Cost as Oracle.Cost
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerDesignation as PlayerDesignation
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Status as Status
import qualified Parun.Types.Zone as Zone
import qualified Parun.Web.Art as Art
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Card as Card
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Icon as Icon
import qualified Parun.Web.Mana as Web.Mana

-- | How each tile and each seat looks and what tapping it sends.
data Marks msg = MkMarks
  { object :: ObjectView.ObjectView -> Card.Cue msg,
    -- | A seat that may be tapped (as a target, say), and how.
    seat :: PlayerId.PlayerId -> Maybe (Card.Cue msg),
    -- | What tapping a card shown by its name alone, a library's
    -- (SeatView.libraryNames), sends, if anything.
    named :: CardName.CardName -> Maybe msg
  }

-- | The marks with every object linked to `oid` either way (Card.linkedTo)
-- marked "linked", for the board to highlight while `oid`'s sheet is open
-- or previewed.
linking :: PlayerView.PlayerView -> ObjectId.ObjectId -> Marks msg -> Marks msg
linking board oid marks =
  let lit = Card.linkedTo board oid
      cue o = let c = object marks o in if Set.member (ObjectView.object o) lit then c {Card.marks = Card.marks c <> ["linked"]} else c
   in marks {object = cue}

-- | The turn bar: the turn and its step, which open the log given, if any
-- (L); the phases as a track of icons, each named for assistive technology
-- and in a tooltip, a tap on which opens the log too (page.js); then the
-- controls given. The current phase is marked (and
-- marked as an extra one, CR 500.8) and those with no step still scheduled
-- passed, none marked before the first turn (CR 103.8).
turnBar :: Naming.Naming -> [Html.Html msg] -> [Html.Html msg] -> PlayerView.PlayerView -> Html.Html msg
turnBar naming entries controls board =
  let current = phaseIndex (PlayerView.phase board)
      ahead = Set.fromList (fmap phaseIndex (Foldable.toList (PlayerView.remaining board)))
      extra = PlayerView.extra board
      shown i
        | not (PlayerView.begun board) = []
        | i == current =
            ["now"]
              <> ( do
                     Monad.guard extra
                     ["extra"]
                 )
        | Set.member i ahead = []
        | otherwise = ["past"]
      label =
        ( if PlayerView.begun board
            then
              [ Element.el "strong" [] [] [Element.string ("Turn " <> show (PlayerView.turn board))],
                Element.el "span" ["dot"] [] [Element.string " \x00b7 "],
                Element.el "span" ["step"] [] [Element.text (moment naming board)]
              ]
            else [Element.el "strong" [] [] [Element.text (moment naming board)]]
        )
          <> ( do
                 Monad.guard extra
                 [Element.el "span" ["extra"] [Element.attr "title" extraTip] [Element.string "Extra"]]
             )
          <> foldMap (pure . daytime) (PlayerView.daytime board)
      -- The log's button, or the bare label while nothing is logged.
      heading
        | Foldable.null entries = Element.el "p" ["turn-label"] [] label
        | otherwise =
            Element.el
              "details"
              ["log"]
              []
              ( Element.el "summary" ["turn-label"] [Element.attr "title" (Text.pack "The log (L)"), Element.attr "aria-keyshortcuts" (Text.pack "L")] label
                  : entries
              )
      track =
        Element.el
          "ol"
          ["phases"]
          [Element.attr "aria-label" (Text.pack "Phases")]
          ( do
              (i, (glyph, cls, full)) <- zip [0 :: Integer ..] phaseIcons
              pure
                ( Element.el
                    "li"
                    (shown i <> cls)
                    ([Element.attr "title" (if i == current && extra then extraTip else Text.pack full)] <> (Monad.guard ((i == current) && PlayerView.begun board) *> [Element.attr "aria-current" (Text.pack "step")]))
                    [Icon.icon [] glyph, Element.el "span" ["sr-only"] [] [Element.string full]]
                )
          )
   in Element.el
        "div"
        ["turn-bar", if yours board then "yours" else "theirs"]
        []
        $ Element.el "div" ["turn-now"] [] [heading, track] : controls

extraTip :: Text.Text
extraTip = Text.pack "An extra phase or step this turn (CR 500.8, 500.9, 514.3a)"

-- | Whether the turn is the viewer's: no one's before the first turn begins
-- (CR 103.8).
yours :: PlayerView.PlayerView -> Bool
yours board = PlayerView.begun board && Just (PlayerView.active board) == PlayerView.viewer board

-- | Whose turn it is and its step: "Your upkeep", "Player 2's end step";
-- before the first turn, the mulligans and opening-hand actions (CR 103.5,
-- 103.6).
moment :: Naming.Naming -> PlayerView.PlayerView -> Text.Text
moment naming board
  | not (PlayerView.begun board) = Text.pack "Before the first turn"
  | otherwise = (if yours board then Text.pack "Your " else possessive naming (PlayerView.active board)) <> Wording.phase (PlayerView.phase board)

-- | Each phase's icon on the track, its classes and its name (CR 500.1).
phaseIcons :: [(Icon.Icon, [String], String)]
phaseIcons =
  [ (Icon.MkBeginning, [], "Beginning phase"),
    (Icon.MkMain, [], "Precombat main phase"),
    (Icon.MkCombat, [], "Combat phase"),
    (Icon.MkMain, ["second"], "Postcombat main phase"),
    (Icon.MkEnding, [], "Ending phase")
  ]

-- | Day or night (CR 732.1), beside the turn.
daytime :: Daytime.Daytime -> Html.Html msg
daytime d =
  let (cls, label, tip) = case d of
        Daytime.Day -> ("day", "\x2600\xFE0E Day", "It is day (CR 732)")
        Daytime.Night -> ("night", "\x263E Night", "It is night (CR 732)")
   in Element.el "span" ["daytime", cls] [Element.attr "title" (Text.pack tip)] [Element.string label]

possessive :: Naming.Naming -> PlayerId.PlayerId -> Text.Text
possessive naming pid = name naming pid <> Text.pack "'s "

-- | A seat's name as the table shows it.
name :: Naming.Naming -> PlayerId.PlayerId -> Text.Text
name = Wording.player

phaseIndex :: Phase.Phase -> Integer
phaseIndex p = case p of
  Phase.Beginning step -> case step of
    BeginningStep.Untap -> 0
    BeginningStep.Upkeep -> 0
    BeginningStep.DrawStep -> 0
  Phase.PrecombatMain -> 1
  Phase.Combat step -> case step of
    CombatStep.BeginningOfCombat -> 2
    CombatStep.DeclareAttackers -> 2
    CombatStep.DeclareBlockers -> 2
    CombatStep.CombatDamage -> 2
    CombatStep.EndOfCombat -> 2
  Phase.PostcombatMain -> 3
  Phase.Ending step -> case step of
    EndingStep.EndStep -> 4
    EndingStep.Cleanup -> 4

-- | The seat whose side is at the foot of the table and whose hand is shown
-- apart: the viewer's, or with none the first in turn order.
foot :: PlayerView.PlayerView -> Maybe PlayerId.PlayerId
foot board = PlayerView.viewer board Applicative.<|> fmap SeatView.player (Maybe.listToMaybe (PlayerView.seats board))

-- | The board with this seat first in turn order, so at the foot where it
-- has no viewer ('foot'); as it is where the seat is not at the table.
turned :: PlayerId.PlayerId -> PlayerView.PlayerView -> PlayerView.PlayerView
turned pid board =
  let (before, from) = break ((== pid) . SeatView.player) (PlayerView.seats board)
   in board {PlayerView.seats = from <> before}

-- | The table: the opponents, the stack, the teammates (CR 808.1) of the seat
-- at the foot, and that seat's own. The others go in turn order from the
-- seat's, those still in the game only (CR 800.4a), side by side where the
-- screen allows; each spell on the stack says its text as `texts` holds it
-- (Card.written).
view :: Naming.Naming -> Marks msg -> Map.Map ObjectId.ObjectId [Text.Text] -> PlayerView.PlayerView -> Html.Html msg
view naming marks texts board =
  let (mine, others) = List.partition ((== foot board) . Just . SeatView.player) (fromFoot board)
      present = filter ((== Status.Playing) . SeatView.status) others
      (teammates, opponents) = List.partition (teammate board) present
      row cls seats =
        do
          Monad.guard (not (Foldable.null seats))
          List.singleton
            ( Element.keyed
                "div"
                ([cls] <> (Monad.guard (Foldable.length seats > 1) *> ["several"]))
                []
                (fmap (\s -> (Text.pack (show (PlayerId.unwrap (SeatView.player s))), seatArea naming marks board False s)) seats)
            )
   in Element.el "div" ["table"] [] $
        seatTabs naming marks board opponents
          <> row "opponents" opponents
          <> stackArea naming marks texts board
          <> row "teammates" teammates
          <> fmap (seatArea naming marks board True) mine

-- | A tab for each of several opponents, by its name and life, shown where
-- the screen has room for one's side at a time (style.css). Which one shows is
-- the page's own (page.js's showSeat), told by its marks where the question or
-- the combat is: "asked", with something to choose, and "fighting", with an
-- attacker.
seatTabs :: Naming.Naming -> Marks msg -> PlayerView.PlayerView -> [SeatView.SeatView] -> [Html.Html msg]
seatTabs naming marks board opponents =
  let controls pid = filter ((== Just pid) . ObjectView.controller) (PlayerView.battlefield board)
      choice = Foldable.any (\mark -> Foldable.elem mark ["choosable", "chosen"]) . Card.marks
      tab s =
        let pid = SeatView.player s
            asked = Foldable.any choice (seat marks pid) || Foldable.any (choice . object marks) (controls pid)
            fighting = Foldable.any (\o -> Map.member (ObjectView.object o) (PlayerView.attackers board)) (controls pid)
            coming = Foldable.length (filter ((== Just pid) . Card.defending board) (Map.elems (PlayerView.attackers board)))
            sign cls glyph said = Element.el "span" ["tab-sign", cls] [Element.attr "role" (Text.pack "img"), Element.attr "aria-label" (Text.pack said)] . (Icon.icon [] glyph :)
         in Element.el
              "button"
              (["seat-tab"] <> (Monad.guard asked *> ["asked"]) <> (Monad.guard fighting *> ["fighting"]))
              [Element.attr "type" (Text.pack "button"), Element.attr "role" (Text.pack "tab"), Element.attr "data-seat-tab" (Text.pack (show (PlayerId.unwrap pid)))]
              ( (Monad.guard (PlayerView.active board == pid && PlayerView.begun board) *> [sign "turn" Icon.MkActive "Their turn" []])
                  <> [Element.el "span" ["seat-name"] [] [Element.text (name naming pid)], Element.string " ", Element.el "span" ["tab-life"] [Element.attr "title" (Text.pack "Life")] [Element.string (show (SeatView.life s))]]
                  <> (Monad.guard (coming > 0) *> [Element.string " ", sign "coming" Icon.MkCombat (show coming <> " attacking") [Element.string (show coming)]])
                  <> (Monad.guard asked *> [Element.el "span" ["sr-only"] [] [Element.string " Something to choose"]])
              )
   in do
        Monad.guard (Foldable.length opponents > 1)
        [Element.keyed "div" ["seat-tabs"] [Element.attr "role" (Text.pack "tablist"), Element.attr "aria-label" (Text.pack "Opponents")] (fmap (\s -> (Text.pack (show (PlayerId.unwrap (SeatView.player s))), tab s)) opponents)]

-- | Whether this seat is on the team of the seat at the foot (CR 102.3), that
-- seat not.
teammate :: PlayerView.PlayerView -> SeatView.SeatView -> Bool
teammate board s =
  let footTeam =
        Monad.join
          ( Maybe.listToMaybe
              (fmap SeatView.team (filter (\other -> Just (SeatView.player other) == foot board) (PlayerView.seats board)))
          )
   in Just (SeatView.player s) /= foot board && Maybe.isJust footTeam && SeatView.team s == footTeam

-- | The seats in turn order (CR 103.1), starting from the one at the foot.
fromFoot :: PlayerView.PlayerView -> [SeatView.SeatView]
fromFoot board =
  let (before, from) = break ((== foot board) . Just . SeatView.player) (PlayerView.seats board)
   in from <> before

-- | The stack, a lane between the seats: always there, so nothing beside it
-- is redrawn as it fills, and with nothing in it while it is empty.
stackArea :: Naming.Naming -> Marks msg -> Map.Map ObjectId.ObjectId [Text.Text] -> PlayerView.PlayerView -> [Html.Html msg]
stackArea naming marks texts board =
  [ Element.el "div" ["stack-lane"] [] $ case PlayerView.stack board of
      [] -> []
      items ->
        [ Element.el
            "section"
            ["stack"]
            [Element.attr "aria-label" (Text.pack "Stack")]
            [ Element.el "h3" ["zone-title"] [] [Element.string "Stack", Element.el "span" ["hint"] [] [Element.string " top resolves first"]],
              Element.keyed "div" ["stack-items"] [] (fmap (\o -> (key o, stackItem naming marks texts board o)) items)
            ]
        ]
  ]

stackItem :: Naming.Naming -> Marks msg -> Map.Map ObjectId.ObjectId [Text.Text] -> PlayerView.PlayerView -> ObjectView.ObjectView -> Html.Html msg
stackItem naming marks texts board o =
  let cue = object marks o
      whose = foldMap (\p -> if Just p == PlayerView.viewer board then Text.pack "You" else name naming p) (ObjectView.controller o)
   in Element.el
        "button"
        (["stack-item", Card.colour (Card.MkLive o)] <> Card.marks cue)
        ([Element.attr "type" (Text.pack "button"), Element.on "click" (Card.tap cue)] <> Card.peeking cue <> Card.objectData board o <> Card.proposing cue)
        ( foldMap (pure . Art.art) (Card.artName board o)
            <> [ Element.el "span" ["who"] [] [Element.text whose],
                 Element.el "span" ["name"] [] [Element.text (Wording.nameOf board o)]
               ]
            <> fmap (Element.el "span" ["detail"] [] . Web.Mana.rich) (Card.stackDetail naming texts board o)
        )

seatArea :: Naming.Naming -> Marks msg -> PlayerView.PlayerView -> Bool -> SeatView.SeatView -> Html.Html msg
seatArea naming marks board own s =
  let pid = SeatView.player s
      permanents = filter ((== Just pid) . ObjectView.controller) (PlayerView.battlefield board)
      -- The seat's own in the command zone (CR 408.1).
      commanded = filter ((== pid) . controllerOr) (PlayerView.command board)
      onBattlefield = Map.fromList (fmap (\o -> (ObjectView.object o, o)) (PlayerView.battlefield board))
      -- An attachment rides with the permanent it is attached to, when that
      -- is on the battlefield; otherwise it stands alone.
      hostOf o = do
        r <- ObjectView.attachedTo o
        oid <- attachedObject r
        if Map.member oid onBattlefield then Just oid else Nothing
      riders =
        Map.fromListWith
          (flip (<>))
          ( do
              o <- PlayerView.battlefield board
              Just h <- [hostOf o]
              pure (h, [o])
          )
      standing = filter (Maybe.isNothing . hostOf) permanents
      (creatures, rest) = List.partition (Wording.isA CardType.Creature) standing
      (lands, others) = List.partition (Wording.isA CardType.Land) rest
      ridersOf o = Map.findWithDefault [] (ObjectView.object o) riders
      tileOf o = Card.tile naming board (object marks o) o
      -- Permanents the seat cannot tell apart on the table (the same tile
      -- but for the object it names, their attachments alike one for one)
      -- share one tile with their count; tapping it acts on the first. A
      -- tile the seat picks among stands alone, host or attachment, since
      -- which one it picks can matter in ways the tile does not draw
      -- (another blocker's pairing); so does one an arrow ends at, since
      -- page.js finds that end by its object alone.
      picking = Card.picking . object marks
      ends = Card.pointedAt board (object marks)
      apart o = picking o || Set.member (ObjectView.object o) ends
      looks = Html.toText . Html.without Card.identifying . tileOf
      -- Two printings are two cards to a player (Printing.identity), though
      -- their tiles look the same.
      -- Two that different effects apply to would show one sheet for both.
      told o = (looks o, ObjectView.printed o, Card.affected naming board o)
      seen o = (told o, List.sort (fmap told (ridersOf o)))
      alike a b = not (Foldable.any apart (a : b : ridersOf a <> ridersOf b)) && seen a == seen b
      group objects = case objects of
        [] -> []
        o : alikeRest ->
          [ ( key o,
              Element.el
                "div"
                ["group"]
                []
                ( tileOf o
                    : ( do
                          Monad.guard (not (Foldable.null alikeRest))
                          [Element.el "span" ["many"] [Element.attr "aria-label" (Text.pack (show (Foldable.length objects) <> " of them"))] [Element.string ("\x00d7" <> show (Foldable.length objects))]]
                      )
                      <> fmap tileOf (ridersOf o)
                )
            )
          ]
      row cls objects = Monad.guard (not (Foldable.null objects)) *> [Element.keyed "div" ["row", cls] [] (Foldable.concatMap group (List.groupBy alike (Wording.ordered board objects)))]
      front = row "front" creatures
      -- Behind the creatures, the other permanents and the lands, sharing a
      -- line but on a tall screen (style.css).
      back = Monad.guard (not (Foldable.null others && Foldable.null lands)) *> [Element.el "div" ["back"] [] (row "others" others <> row "lands" lands)]
      labelled cls glyph title objects = Monad.guard (not (Foldable.null objects)) *> [Element.el "div" ["row", cls] [Element.attr "aria-label" (Text.pack title)] (Element.el "span" ["row-label"] [] (foldMap (pure . Icon.icon []) glyph <> [Element.string title]) : fmap tileOf objects)]
      extra = labelled "command" (Icon.zoneIcon Zone.Command) "Command zone" commanded
      field = Element.el "div" ["battlefield"] [] (if own then front <> back <> extra else extra <> back <> front)
      empty = Monad.guard (Foldable.null permanents && Foldable.null commanded) *> [Element.el "p" ["empty"] [] [Element.string "No permanents"]]
   in Element.el
        "section"
        ["seat", if own then "you" else if teammate board s then "teammate" else "opponent"]
        [Element.attr "aria-label" (if Just pid == PlayerView.viewer board then Text.pack "Your side" else name naming pid)]
        (if own then empty <> [field, seatHead naming marks board own s] else [seatHead naming marks board own s, field] <> empty)

seatHead :: Naming.Naming -> Marks msg -> PlayerView.PlayerView -> Bool -> SeatView.SeatView -> Html.Html msg
seatHead naming marks board own s =
  let pid = SeatView.player s
      you = Just pid == PlayerView.viewer board
      label = if you then Text.pack "You" else name naming pid
      lifeBox = Element.keyed "span" ["life"] [Element.attr "title" (Text.pack "Life"), Element.attr "data-seat-life" (Text.pack (show (PlayerId.unwrap pid)))] [(Text.pack (show (SeatView.life s)), Element.el "span" ["value"] [] [Element.string (show (SeatView.life s))])]
      -- A seat that may be chosen is a button, ringed as a tile is.
      identity = case seat marks pid of
        Just cue -> Element.button (["who"] <> Card.marks cue) (Card.tap cue) [Element.el "span" ["seat-name"] [] [Element.text label], lifeBox]
        Nothing -> Element.el "div" ["who"] [] [Element.el "span" ["seat-name"] [] [Element.text label], lifeBox]
      chipWith extra cls k v tip =
        Element.el
          "span"
          ["count", cls]
          (Element.attr "title" (Text.pack tip) : extra)
          ([Element.el "span" ["k"] [] k] <> (Monad.guard (not (Foldable.null v)) *> [Element.string v]))
      chip cls = chipWith [] cls . pure . Element.string
      -- A chip whose key is an icon before its word.
      iconChip cls glyph word = chipWith [] cls [Icon.icon [] glyph, Element.string (" " <> word)]
      -- A hidden zone's chip, which names its traffic (Card.traffic).
      zoneChip z = chipWith (Card.traffic board pid z) "zone" . iconLabel (Icon.zoneIcon z)
      -- A public zone's pile, newest first.
      zonePile z title = pile naming marks board [] (Card.traffic board pid z) (Icon.zoneIcon z) title . reverse
      keyedBy k = fmap ((,) (Text.pack k))
      counterWord = Text.unpack . Oracle.Cost.playerCounterWord
      -- CR 903.10a: the combat damage each commander has dealt the seat, in
      -- one quiet chip by the most any one has dealt, opening to each by its
      -- name up to its comma; nothing until one has.
      whose owner = if Just owner == PlayerView.viewer board then "your" else Text.unpack (name naming owner) <> "'s"
      dealtBy =
        do
          (owner, dealt) <- Map.toList (SeatView.commanderDamage s)
          (commander, n) <- Map.toList dealt
          Monad.guard (n > 0)
          pure (owner, commander, n)
      dealtLine (owner, commander, n) =
        Element.el
          "span"
          ["dealt"]
          [Element.attr "title" (Text.pack ("Combat damage dealt by " <> Text.unpack (CardName.unwrap commander) <> ", " <> whose owner <> " commander (CR 903.10a)"))]
          [Element.el "span" ["k"] [] [Element.string (takeWhile (/= ',') (Text.unpack (CardName.unwrap commander)))], Element.string (show n)]
      commanderDamage =
        do
          let most = Foldable.maximum (0 : fmap (\(_, _, n) -> n) dealtBy)
          Monad.guard (not (Foldable.null dealtBy))
          List.singleton
            ( Element.el
                "details"
                ["count", "commander-damage"]
                []
                [ Element.el
                    "summary"
                    []
                    [Element.attr "title" (Text.pack "Commander damage: the most one commander has dealt (CR 903.10a)"), Element.attr "aria-label" (Text.pack (show most <> " commander damage"))]
                    [Icon.icon [] Icon.MkCombat, Element.string (show most)],
                  Element.el "span" ["dealt-by"] [] (fmap dealtLine dealtBy)
                ]
            )
      -- CR 905.2b: each list of notes the seat keeps, which every player may
      -- look at, opening to what is on it: the draft's, then this game's.
      notes =
        do
          (said, lists) <- [("drafting", SeatView.draftNotes s), ("this game", SeatView.gameNotes s)]
          (card, list) <- Map.toList lists
          Monad.guard (not (Foldable.null list))
          List.singleton
            ( Element.el
                "details"
                ["count", "notes"]
                []
                [ Element.el "summary" [] [Element.attr "title" (Text.pack ("Noted " <> said <> " for " <> Text.unpack (CardName.unwrap card)))] [Element.el "span" ["k"] [] [Element.text (CardName.unwrap card)], Element.string (show (Foldable.length list))],
                  Element.el "span" ["dealt-by"] [] [Element.text (Text.intercalate (Text.pack ", ") (fmap (Wording.note (name naming)) (Foldable.toList list)))]
                ]
            )
      -- The seat's team (CR 808.1), or that it is an archenemy (CR
      -- 904.2a / 904.12b) in its team's place, designations (CR 726.1,
      -- 727.1, 701.54c, 702.179b, 702.131c, 702.195b, 309.7) and player
      -- counters (CR 122.1).
      designations =
        ( if SeatView.archenemy s
            then [iconChip "archenemy" Icon.MkArchenemy "Archenemy" "" "An archenemy, who sets a scheme in motion on each of their turns (CR 904.2a, 904.9)"]
            else do
              Just team <- [SeatView.team s]
              pure (chip "team" (Text.unpack (Wording.team team)) "" ("On " <> Text.unpack (Wording.team team) <> " (CR 808.1)"))
        )
          <> ( do
                 (crown, holder) <- Map.toList (PlayerView.crowns board)
                 Monad.guard (holder == pid)
                 pure $ case crown of
                   Crown.Monarch -> iconChip "monarch" Icon.MkCrown "Monarch" "" "The monarch draws a card at the beginning of their end step (CR 726)"
                   Crown.HeadChef -> iconChip "head-chef" Icon.MkHeadChef "Head chef" "" "The head chef creates a Food token at the beginning of their end step (like the monarch, CR 726)"
             )
          <> ( do
                 Monad.guard (PlayerView.initiative board == Just pid)
                 [iconChip "initiative" Icon.MkInitiative "Initiative" "" "Has the initiative: ventures into Undercity on taking it and at their upkeep (CR 727)"]
             )
          <> ( do
                 Monad.guard (SeatView.ringTemptations s > 0)
                 [iconChip "ring" Icon.MkRing "The Ring" (show (SeatView.ringTemptations s)) "Times the Ring has tempted this player (CR 701.54)"]
             )
          <> ( do
                 Just n <- [SeatView.speed s]
                 pure (iconChip "speed" Icon.MkSpeed "Speed" (show n) "Speed (CR 702.179)")
             )
          <> ( do
                 Monad.guard (SeatView.coolness s > 0)
                 [chip "coolness" "Coolness" (show (SeatView.coolness s) <> "%") "How cool this player is (Rainbow Dash)"]
             )
          <> fmap (\d -> chip "blessing" (designationName d) "" (designationTip d)) (Set.toList (SeatView.designations s))
          <> ( do
                 Monad.guard (SeatView.completedDungeons s > 0)
                 [iconChip "dungeons" Icon.MkDungeon "Dungeons" (show (SeatView.completedDungeons s)) "Dungeons completed (CR 309.7)"]
             )
          <> ( do
                 Monad.guard (SeatView.psychicDamage s > 0)
                 [chip "player-counter" "Psychic" (show (SeatView.psychicDamage s)) "Psychic damage dealt to this player, who loses the game at 20"]
             )
          <> fmap (\(kind, n) -> counterChip kind (capitalized (counterWord kind)) (show n) (counterWord kind <> " counters")) (filter (\(_, n) -> n > 0) (Map.toList (SeatView.counters s)))
      -- Poison counters (CR 122.1f) by a droplet, as the monarch by a crown.
      counterChip kind word = case kind of
        PlayerCounterKind.Poison -> iconChip "poison" Icon.MkPoison word
        _ -> chip "player-counter" word
      -- CR 102.1 / 117.1: whose turn it is and who holds priority, each
      -- by its icon, its words said to assistive technology.
      marker cls glyph said = chipWith [Element.attr "role" (Text.pack "img"), Element.attr "aria-label" (Text.pack said)] cls [Icon.icon [] glyph] ""
      holding =
        (Monad.guard ((PlayerView.active board == pid) && PlayerView.begun board) *> [marker "turn" Icon.MkActive (if you then "Your turn" else "Their turn") "Whose turn it is: the active player (CR 102.1)"])
          <> (Monad.guard (PlayerView.priority board == Just pid) *> [marker "priority" Icon.MkPriority (if you then "You have priority" else "Has priority") "Holds priority (CR 117.1)"])
      aimed = Card.targetingPlayer board pid
   in Element.el
        "div"
        (["seat-head"] <> (Monad.guard (not (Foldable.null aimed)) *> ["targeted"]))
        (Monad.guard (not (Foldable.null aimed)) *> [Element.attr "title" (Text.pack "Targeted by " <> Wording.listing aimed)])
        $ [ identity,
            -- Keyed, so a chip coming or going leaves a pile the player
            -- opened its node, and so open.
            Element.keyed
              "div"
              ["counts"]
              []
              ( keyedBy "holding" holding
                  <> keyedBy "commander-damage" commanderDamage
                  <> keyedBy "hand" (if own || SeatView.handSize s == 0 then [zoneChip Zone.Hand "Hand" (show (SeatView.handSize s)) "Cards in hand"] else [handPile naming marks board s])
                  <> keyedBy "library" (if Foldable.null (SeatView.libraryNames s) then [zoneChip Zone.Library "Library" (show (SeatView.librarySize s)) "Cards in library"] else [namesPile marks (Card.traffic board pid Zone.Library) (Icon.zoneIcon Zone.Library) "Library" (SeatView.libraryNames s)])
                  <> fmap (\(deck, cards) -> let title = capitalized (Text.unpack (Wording.sideDeck deck)) in (Text.pack title, namesPile marks [] Nothing title cards)) (filter (not . Foldable.null . snd) (Map.toList (SeatView.sideDeckNames s)))
                  <> keyedBy "graveyard" (zonePile Zone.Graveyard "Graveyard" (SeatView.graveyard s))
                  <> keyedBy "exile" (zonePile Zone.Exile "Exile" (SeatView.exile s))
                  <> keyedBy "ante" (zonePile Zone.Ante "Ante" (SeatView.ante s))
                  <> keyedBy "phased" (pile naming marks board ["phased"] [] (Just Icon.MkPhasedOut) "Phased out" (phasedOut board pid))
                  <> keyedBy "designation" designations
                  <> keyedBy "notes" notes
              )
          ]
          <> ( do
                 Monad.guard (not (Foldable.null (Mana.unwrap (SeatView.manaPool s))))
                 [Element.el "div" ["pool"] [Element.attr "title" (Text.pack "Mana pool")] [Element.el "span" ["k"] [] [Element.string "Pool"], Web.Mana.pool (SeatView.manaPool s)]]
             )
          <> (Monad.guard (not (Foldable.null (SeatView.library s))) *> [Element.el "div" ["seen"] [] (Element.el "span" ["k"] [] [Element.string "Library, top first"] : fmap (\o -> Card.tile naming board (object marks o) o) (SeatView.library s))])

designationName :: PlayerDesignation.PlayerDesignation -> String
designationName d = case d of
  PlayerDesignation.CitysBlessing -> "City's blessing"
  PlayerDesignation.EnduringStory -> "Enduring story"

designationTip :: PlayerDesignation.PlayerDesignation -> String
designationTip d = case d of
  PlayerDesignation.CitysBlessing -> "Has the city's blessing (CR 702.131)"
  PlayerDesignation.EnduringStory -> "Has an enduring story (CR 702.195)"

capitalized :: String -> String
capitalized word = case word of
  c : rest -> Char.toUpper c : rest
  [] -> []

-- | A chip's name: its icon where it has one, the name then said to
-- assistive technology alone, else the name.
iconLabel :: Maybe Icon.Icon -> String -> [Html.Html msg]
iconLabel glyph title = case glyph of
  Just i -> [Icon.icon [] i, Element.el "span" ["sr-only"] [] [Element.string title]]
  Nothing -> [Element.string title]

-- | A public pile, a chip by its name and count opening to its cards in
-- the order given (piledTiles), its summary carrying the attributes given (a
-- zone's traffic, Card.traffic); nothing while it is empty.
pile :: Naming.Naming -> Marks msg -> PlayerView.PlayerView -> [String] -> [Attribute.Attribute msg] -> Maybe Icon.Icon -> String -> [ObjectView.ObjectView] -> [Html.Html msg]
pile naming marks board classes summaryAttributes glyph title objects = case objects of
  [] -> []
  _ ->
    [ opening
        classes
        False
        (Element.attr "title" (Text.pack title) : summaryAttributes)
        [Element.el "span" ["k"] [] (iconLabel glyph title), Element.string (show (Foldable.length objects))]
        (piledTiles naming marks board objects)
    ]

-- | A chip opening to its cards, by its summary's attributes and contents;
-- held open where so given, and otherwise as the player leaves it (page.js's
-- setProp).
opening :: [String] -> Bool -> [Attribute.Attribute msg] -> [Html.Html msg] -> [(Text.Text, Html.Html msg)] -> Html.Html msg
opening classes held summaryAttributes summary cards =
  Element.el
    "details"
    (["count", "zone", "pile"] <> classes)
    (Monad.guard held *> [Element.attr "open" Text.empty])
    [ Element.el "summary" [] summaryAttributes summary,
      Element.keyed "div" ["pile-cards"] [] cards
    ]

-- | A face-down pile a spectator is shown whole, a chip by its name and
-- count opening to its cards' names, top first, each opening its card
-- ('named'). Keyed from the bottom, so a card drawn leaves the rest as they were.
namesPile :: Marks msg -> [Attribute.Attribute msg] -> Maybe Icon.Icon -> String -> [CardName.CardName] -> Html.Html msg
namesPile marks summaryAttributes glyph title cards =
  let size = Foldable.length cards
      line (n, card) =
        ( Text.pack (show (size - n)),
          Element.el
            "button"
            ["named-card"]
            ([Element.attr "type" (Text.pack "button")] <> foldMap (\msg -> [Element.on "click" msg]) (named marks card))
            [Element.el "span" ["k"] [] [Element.string (show n)], Element.text (CardName.unwrap card)]
        )
   in opening
        ["names"]
        False
        ([Element.attr "title" (Text.pack (title <> ", top first")), Element.attr "aria-label" (Text.pack (title <> ", " <> show size <> (if size == 1 then " card" else " cards") <> ", top first"))] <> summaryAttributes)
        [Element.el "span" ["k"] [] (iconLabel glyph title), Element.string (show size)]
        (fmap line (zip [1 ..] cards))

-- | CR 406.4: the cards in no face-down exiled pile, then each pile's under a
-- heading, by its number and how many of its cards are here.
piledTiles :: Naming.Naming -> Marks msg -> PlayerView.PlayerView -> [ObjectView.ObjectView] -> [(Text.Text, Html.Html msg)]
piledTiles naming marks board objects =
  let within n = filter ((== n) . ObjectView.faceDownPile) objects
      numbers = Set.toAscList (Set.fromList (Maybe.mapMaybe ObjectView.faceDownPile objects))
      heading n =
        let size = Foldable.length (within (Just n))
            said = Text.unpack (Wording.faceDownPile n) <> " (" <> show size <> (if size == 1 then " card)" else " cards)")
         in (Text.pack ("face-down-" <> show n), Element.el "h4" ["pile-title"] [] [Element.string (capitalized said)])
   in keyedTiles naming marks board (within Nothing)
        <> Foldable.concatMap (\n -> heading n : keyedTiles naming marks board (within (Just n))) numbers

keyedTiles :: Naming.Naming -> Marks msg -> PlayerView.PlayerView -> [ObjectView.ObjectView] -> [(Text.Text, Html.Html msg)]
keyedTiles naming marks board = fmap (\o -> (key o, Card.tile naming board (object marks o) o))

-- | Another seat's hand, a chip by its count, how many of its cards the viewer
-- sees (CR 402.3, 701.20a) and how many it saw earlier (SeatView.knownHand),
-- opening to those and a back for each of the rest; held open while the prompt
-- offers one seen now, or where a view of no seat's shows it whole and only
-- two players are left, whose hands both fit beside the battlefields.
handPile :: Naming.Naming -> Marks msg -> PlayerView.PlayerView -> SeatView.SeatView -> Html.Html msg
handPile naming marks board s =
  let size = SeatView.handSize s
      seen = Natural.length (SeatView.hand s)
      recalled = Natural.length (SeatView.knownHand s)
      -- Only its sheet to open, whatever the prompt offers.
      recalling o =
        let cue = object marks o
         in cue {Card.marks = ["reads", Card.remembered], Card.tap = maybe (Card.tap cue) (\(_, _, open) -> open) (Card.peek cue), Card.proposed = []}
      hidden = Natural.minusSaturating size (seen + recalled)
      duel = Foldable.length (filter ((== Status.Playing) . SeatView.status) (PlayerView.seats board)) == 2
      cards n = if n == 1 then "card" else "cards"
      said = "Hand, " <> show size <> " " <> cards size <> (if seen == 0 then "" else ", " <> show seen <> " seen") <> (if recalled == 0 then "" else ", " <> show recalled <> " seen earlier")
      icon glyph = Element.el "span" ["k"] [] [Icon.icon [] glyph]
   in opening
        []
        (Foldable.any (Card.picking . object marks) (SeatView.hand s) || (Maybe.isNothing (PlayerView.viewer board) && hidden == 0 && duel))
        ([Element.attr "title" (Text.pack "Cards in hand"), Element.attr "aria-label" (Text.pack said)] <> Card.traffic board (SeatView.player s) Zone.Hand)
        ([icon Icon.MkHand, Element.string (show size)] <> (Monad.guard (seen > 0) *> [icon Icon.MkSeen, Element.string (show seen)]) <> (Monad.guard (recalled > 0) *> [Element.el "span" [Card.remembered] [] [icon Icon.MkSeen, Element.string (show recalled)]]))
        ( keyedTiles naming marks board (Wording.handOrder board (SeatView.hand s))
            <> keyedTiles naming marks {object = recalling} board (Wording.handOrder board (SeatView.knownHand s))
            <> ( do
                   Monad.guard (hidden > 0)
                   [(Text.pack "unseen", Element.el "div" ["unseen"] [Element.attr "role" (Text.pack "img"), Element.attr "aria-label" (Text.pack (show hidden <> " unseen " <> cards hidden))] (List.genericReplicate hidden Card.unseen))]
               )
        )

controllerOr :: ObjectView.ObjectView -> PlayerId.PlayerId
controllerOr o = Maybe.fromMaybe (ObjectView.owner o) (ObjectView.controller o)

-- | The seat's phased-out permanents (CR 702.26b), by the seat each phased
-- out under; an attachment that phased out with its host (CR 702.26g) rides
-- just after it, as one on the battlefield rides with its host.
phasedOut :: PlayerView.PlayerView -> PlayerId.PlayerId -> [ObjectView.ObjectView]
phasedOut board pid =
  let everyPhased = PlayerView.phasedOut board
      ids = Set.fromList (fmap ObjectView.object everyPhased)
      hostOf o = do
        oid <- attachedObject =<< ObjectView.attachedTo o
        Monad.guard (Set.member oid ids)
        pure oid
      riders =
        Map.fromListWith
          (flip (<>))
          ( do
              o <- everyPhased
              Just h <- [hostOf o]
              pure (h, [o])
          )
      standing = filter (\o -> controllerOr o == pid && Maybe.isNothing (hostOf o)) everyPhased
   in Foldable.concatMap (\o -> o : Map.findWithDefault [] (ObjectView.object o) riders) standing

-- | The hand of the seat at the foot, apart from the table so it is always in
-- reach: how many cards it holds, and those the viewer sees.
hand :: Naming.Naming -> Marks msg -> PlayerView.PlayerView -> [Html.Html msg]
hand naming marks board = fmap (handArea naming marks board) (filter ((== foot board) . Just . SeatView.player) (PlayerView.seats board))

handArea :: Naming.Naming -> Marks msg -> PlayerView.PlayerView -> SeatView.SeatView -> Html.Html msg
handArea naming marks board s =
  Element.el
    "section"
    ["hand"]
    [Element.attr "aria-label" (if Just (SeatView.player s) == PlayerView.viewer board then Text.pack "Your hand" else possessive naming (SeatView.player s) <> Text.pack "hand")]
    [ Element.el "h3" ["zone-title"] [] [Element.string ("Hand \x00b7 " <> show (SeatView.handSize s))],
      -- The tiles narrow, then overlap, by as much as fits them all in one
      -- row (style.css reads the count).
      Element.keyed "div" ["hand-cards"] [Element.attr "style" (Text.pack ("--n: " <> show (Foldable.length (SeatView.hand s))))] (fmap (\o -> (key o, Card.tile naming board (object marks o) o)) (Wording.handOrder board (SeatView.hand s)))
    ]

key :: ObjectView.ObjectView -> Text.Text
key o = Text.pack (show (ObjectId.unwrap (ObjectView.object o)))

attachedObject :: Recipient.Recipient -> Maybe ObjectId.ObjectId
attachedObject r = case r of
  Recipient.ToCreature oid -> Just oid
  Recipient.ToPlaneswalker oid -> Just oid
  Recipient.ToBattle oid -> Just oid
  Recipient.ToObject oid -> Just oid
  Recipient.ToPlayer _ -> Nothing
  Recipient.ToPile _ -> Nothing
  Recipient.ToTracker _ -> Nothing

-- | The seats to choose between, a button each by its label, the one chosen
-- pressed, under this name for assistive technology.
seatPicker :: String -> (PlayerId.PlayerId -> msg) -> Maybe PlayerId.PlayerId -> [(PlayerId.PlayerId, Text.Text)] -> Html.Html msg
seatPicker label choose current among =
  Element.el
    "div"
    ["segmented", "seats"]
    [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack label)]
    ( do
        (pid, called) <- among
        let on = Just pid == current
        pure (Element.el "button" (Monad.guard on *> ["on"]) [Element.attr "type" (Text.pack "button"), Element.attr "aria-pressed" (Text.pack (if on then "true" else "false")), Element.on "click" (choose pid)] [Element.text called])
    )
