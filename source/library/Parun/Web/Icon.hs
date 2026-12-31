{-# LANGUAGE Safe #-}

-- | The client's own icons, apart from the game's symbols (Parun.Web.Mana):
-- each a @<symbol>@ in the page's sprite (index.html), drawn in the text's
-- colour.
module Parun.Web.Icon where

import qualified Data.Text as Text
import qualified Parun.Types.Zone as Zone
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html

-- | An icon the sprite draws; Parun.Web.IconSpec proves the two lists equal.
data Icon
  = -- | The beginning phase: a sunrise.
    MkBeginning
  | -- | A main phase: a card.
    MkMain
  | -- | The combat phase, and commander damage (CR 903.10a): crossed swords.
    MkCombat
  | -- | The ending phase: a sunset.
    MkEnding
  | -- | The settings: a cog.
    MkGear
  | -- | The game's menu: three lines.
    MkMenu
  | -- | A bot's seat: a robot's head.
    MkBot
  | -- | A replay's end, mirrored its start: a triangle against a bar.
    MkSkip
  | -- | A replay's next turn, mirrored its previous: two triangles.
    MkTurn
  | -- | A replay's next entry, mirrored its previous, and playing it: a
    -- triangle.
    MkStep
  | -- | Pausing a replay: two bars.
    MkPause
  | -- | A legendary permanent (CR 205.4d), and the monarch (CR 726): a crown.
    MkCrown
  | -- | A hand (CR 402): two cards fanned.
    MkHand
  | -- | A library (CR 401): a squared stack of cards.
    MkLibrary
  | -- | A graveyard (CR 404): a tombstone.
    MkGraveyard
  | -- | Exile (CR 406): an arrow leaving a card.
    MkExile
  | -- | The command zone (CR 408): a pennant.
    MkCommand
  | -- | The ante zone (CR 407): a stack of coins.
    MkAnte
  | -- | An archenemy (CR 904.2a): a horned mask.
    MkArchenemy
  | -- | Poison counters (CR 122.1f): a droplet.
    MkPoison
  | -- | The active player (CR 102.1): a turning arrow.
    MkActive
  | -- | Holding priority (CR 117.1): an hourglass.
    MkPriority
  | -- | The initiative (CR 727): a torch.
    MkInitiative
  | -- | The head chef: a chef's hat.
    MkHeadChef
  | -- | The Ring tempting a player (CR 701.54): a ring.
    MkRing
  | -- | Speed (CR 702.179): a gauge.
    MkSpeed
  | -- | Completed dungeons (CR 309.7): an arched door.
    MkDungeon
  | -- | Phased out (CR 702.26b): a card's dashed outline.
    MkPhasedOut
  | -- | The cards seen in a hidden zone (CR 400.2), and reading a card: an eye.
    MkSeen
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | The id of an icon's @<symbol>@ in the sprite.
iconId :: Icon -> Text.Text
iconId i = Text.pack . ("ui-" <>) $ case i of
  MkBeginning -> "beginning"
  MkMain -> "main"
  MkCombat -> "combat"
  MkEnding -> "ending"
  MkGear -> "gear"
  MkMenu -> "menu"
  MkBot -> "bot"
  MkSkip -> "skip"
  MkTurn -> "turn"
  MkStep -> "step"
  MkPause -> "pause"
  MkCrown -> "crown"
  MkHand -> "hand"
  MkLibrary -> "library"
  MkGraveyard -> "graveyard"
  MkExile -> "exile"
  MkCommand -> "command"
  MkAnte -> "ante"
  MkArchenemy -> "archenemy"
  MkPoison -> "poison"
  MkActive -> "active"
  MkPriority -> "priority"
  MkInitiative -> "initiative"
  MkHeadChef -> "head-chef"
  MkRing -> "ring"
  MkSpeed -> "speed"
  MkDungeon -> "dungeon"
  MkPhasedOut -> "phased-out"
  MkSeen -> "seen"

-- | A zone's icon, where it has one.
zoneIcon :: Zone.Zone -> Maybe Icon
zoneIcon z = case z of
  Zone.Hand -> Just MkHand
  Zone.Library -> Just MkLibrary
  Zone.Graveyard -> Just MkGraveyard
  Zone.Exile -> Just MkExile
  Zone.Command -> Just MkCommand
  Zone.Battlefield -> Nothing
  Zone.Stack -> Nothing
  Zone.Ante -> Just MkAnte

-- | An icon, hidden from assistive technology: what it means is said by
-- the element holding it.
icon :: [String] -> Icon -> Html.Html msg
icon classes i =
  Element.el
    "svg"
    ("icon" : classes)
    [Element.attr "viewBox" (Text.pack "0 0 24 24"), Element.attr "aria-hidden" (Text.pack "true"), Element.attr "focusable" (Text.pack "false")]
    [Element.el "use" [] [Element.attr "href" (Text.pack "#" <> iconId i)] []]

-- | A spinner, an arc turning on a faint ring: something is loading.
loading :: [String] -> Html.Html msg
loading classes =
  Element.el
    "svg"
    ("icon" : "spinner" : classes)
    [Element.attr "viewBox" (Text.pack "0 0 24 24"), Element.attr "aria-hidden" (Text.pack "true"), Element.attr "focusable" (Text.pack "false")]
    [ Element.el "circle" ["track"] [Element.attr "cx" (Text.pack "12"), Element.attr "cy" (Text.pack "12"), Element.attr "r" (Text.pack "9")] [],
      Element.el "path" ["arc"] [Element.attr "d" (Text.pack "M12 3a9 9 0 0 1 9 9")] []
    ]
