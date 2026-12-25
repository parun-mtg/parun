{-# LANGUAGE Safe #-}

module Parun.Types.ObjectChoices where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 607.2d: the choices made for one object, as Parun.Types.Object holds
-- them, Parun.Types.LastKnown keeps them and Parun.Types.ObjectView shows them.
-- Parun.Types.Chosen names each field.
--
-- Every field is KEYED BY THE ACQUISITION of the choosing ability (CR 607.5): a
-- pair of linked abilities a copy effect brings never made the choice its
-- reading ability asks after, so that reference is undefined (CR 607.5a) until
-- the copy ends. An absent key is that undefined choice. data/scenarios/copy's
-- CR 607.5a scenarios prove it.
--
-- Strict for LastKnown, which must hold no thunk that would retain its board.
data ObjectChoices = MkObjectChoices
  { -- | CR 614.1c: the colours this object's controller chose as it entered --
    -- one (Painter's Servant) or two (Tablet of the Guilds). Read by Modification.ChosenColor and by
    -- Filter.HasChosenColor (Gauntlet of Power) off the effect's SOURCE, never off
    -- the affected object.
    colors :: !(Map.Map Acquisition.Acquisition (Set.Set Color.Color)),
    -- | CR 105.2c: the acquisitions whose choice of colours picked colorless
    -- instead (ColorlessOption.OrColorless, Angelic Intervention). Read with
    -- `colors`.
    colorless :: !(Map.Map Acquisition.Acquisition ()),
    -- | CR 614.1c: the subtypes this object's controller chose as it entered,
    -- in the order chosen -- a basic land type (Convincing Mirage), a creature
    -- type (Pillar of Origins), or two (Illusionary Terrain), read by a
    -- ChoiceOrdinal; or one per player in APNAP order (CR 101.4), read whole by
    -- ChoiceReading.AnyChoice (Harsh Mercy) or by its chooser
    -- (ChoiceReading.CandidateOwner, Grave Sifter); or each noted after the
    -- last as a chapter resolved (CR 607.2e, Long List of the Ents), read
    -- by ChoiceOrdinal.Latest. Also the type a spell's
    -- Behold cost chose as it was paid (Behold.chosenType). Read by
    -- Quantity.ChosenSubtypes, a count, and by
    -- Modification.ChosenSubtype and Filter.HasChosenSubtype off the
    -- effect's SOURCE -- in a CR 106.6 restriction through the value
    -- Parun.Engine.Production.sourceChoicesOf bakes onto a mana unit at production.
    -- A sibling of `colors` rather than one generalized choice map, whose
    -- sum-typed value every reader would have to re-narrow.
    subtype :: !(Map.Map Acquisition.Acquisition (NonEmpty.NonEmpty ChosenSubtype.ChosenSubtype)),
    -- | CR 614.1c: the card types this object's controller chose as it entered
    -- (Umori, the Collector) or as it resolved (CR 608.2d, Rite of Ruin's three),
    -- in the order chosen, read by a ChoiceOrdinal. Read by
    -- Filter.HasChosenCardType off the effect's SOURCE.
    cardType :: !(Map.Map Acquisition.Acquisition (NonEmpty.NonEmpty CardType.CardType)),
    -- | CR 201.4: the card names chosen for this object, keyed by who chose each. FOUR moments
    -- write it -- CR 614.1c's as-enters choice (Null Chamber), CR 607.2d's as it
    -- becomes attached (Psychic Paper), CR 608.2d's
    -- on-resolution one (Ancient Vendetta) and CR 702.106a's hidden agenda
    -- (Immediate Action) -- and every reader asks the effect's SOURCE.
    --
    -- Names PER CHOOSER: Null Chamber's prohibition asks whether a name is any
    -- chooser's, Conundrum Sphinx's "the name they chose" asks after one
    -- player's (Filter.HasChosenName's NameChooser). One each, but two for CR
    -- 702.106f's double agenda (Summoner's Bond), and as many as were chosen
    -- where the instruction keeps the earlier ones (Day of the Moon). Empty for everything that
    -- never chose, which matches no card at all (CR 201.2a).
    --
    -- ASSIGNED by every writer but a ChooseCardName that keeps the earlier names
    -- (ChooseCardName.earlier): the later choice is otherwise the whole of what
    -- "the chosen name" means (Petra Sphinx activated twice, Parun.ResolveSpec).
    names :: !(Map.Map Acquisition.Acquisition (Map.Map PlayerId.PlayerId (Set.Set CardName.CardName))),
    -- | CR 614.1c / 701.27i / 702.174a: the players chosen for this object, keyed
    -- by which choice -- the one its controller made as it entered (Stuffy Doll),
    -- transformed (Shinryu, Transcendent Rival) or resolved a linked choice
    -- (Imprison This Insolent Wretch, ChoosePlayer.linked), and the
    -- opponent each gift instance's cost promised (Scrapshooter), one per paid
    -- instance (CR 118.8a), and the player who secretly made the object's choice
    -- (PlayerChoice.SecretChooser, A Killer Among Us). Read by PlayerRef.ChosenPlayerOfBound off the
    -- effect's SOURCE -- a triggered ability's payload rather than a
    -- Modification, which is what makes the family's shared property "read off
    -- the effect's source" rather than "read by a Modification".
    --
    -- CR 400.7d carries the promises to the permanent the spell becomes.
    players :: !(Map.Map Acquisition.Acquisition (Map.Map PlayerChoice.PlayerChoice PlayerId.PlayerId)),
    -- | CR 607.2d: the numbers chosen for this object, in the order chosen, the
    -- last being "the chosen number": one, assigned by each choice
    -- (Shapeshifter's as it enters and each upkeep), or every one a Distinct
    -- choice made (The Toymaker's Trap's "that hasn't been chosen"); CR 607.2g's life paid as
    -- it entered (Phyrexian Processor), and a linked Effect.PayAny's amount
    -- (Maralen of the Mornsong Avatar). Read by Quantity.ChosenNumber
    -- off the effect's SOURCE.
    number :: !(Map.Map Acquisition.Acquisition (NonEmpty.NonEmpty Natural.Natural)),
    -- | CR 101.4 / 607.2f: `number`'s per-chooser sibling, for a word each
    -- player chooses (ChooseQuality.chooser's EachPlayer): the 1-based
    -- position of the word each player last chose for this object, ASSIGNED
    -- per player by each choice. Read by SourcePlayer.LastChoseWord off the
    -- effect's SOURCE (Two Streams Facility).
    numberBy :: !(Map.Map Acquisition.Acquisition (Map.Map PlayerId.PlayerId Natural.Natural)),
    -- | CR 607.2d: the objects last chosen for this object by a
    -- ChoosePermanents.linked choice (Zenos yae Galvus's "choose a creature an
    -- opponent controls"), ASSIGNED by each choice, `names`' posture. Read
    -- by LeavingPermanent.Chosen off the trigger's BEARER.
    objects :: !(Map.Map Acquisition.Acquisition (Set.Set ObjectId.ObjectId))
  }
  deriving (Eq, Ord, Show)

-- | Nothing chosen.
empty :: ObjectChoices
empty =
  MkObjectChoices
    { colors = Map.empty,
      colorless = Map.empty,
      subtype = Map.empty,
      cardType = Map.empty,
      names = Map.empty,
      players = Map.empty,
      number = Map.empty,
      numberBy = Map.empty,
      objects = Map.empty
    }
