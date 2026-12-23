{-# LANGUAGE Safe #-}

module Parun.Types.Search where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SearchPortion as SearchPortion
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as Zone

-- | CR 701.23's search: who looks, whose zones are looked through, how many
-- cards, which cards, and where they go.

-- The two PlayerRefs are the reason the fields are named. CR 701.23a's looking
-- and CR 400.1's ownership are independent -- Extract's "search target player's
-- library" says You/InSlot -- and both fields have the same type, so a
-- positional payload lets a card file swap the searcher and the owner and still
-- decode. Every other producer says the same ref twice, which is exactly the
-- shape under which such a swap goes unnoticed.
--
-- Independent does not mean unrelated. Two independent refs cross, so a card
-- whose searcher names the whole table -- Jungle Wayfinder's "each player may
-- search THEIR library" -- would have every player search every library, which
-- is a different and strictly larger instruction. The COUPLED reading is spelled
-- by an `owner` of PlayerRef.Candidate: the library read is whichever searcher
-- the resolution has reached. CR 701.23a says only how to LOOK, so WHICH library
-- is the card's own sentence, and "their library" names the searcher's -- one
-- instruction applied per player rather than a fold of its own.
data Search = MkSearch
  { searcher :: PlayerRef.PlayerRef,
    owner :: PlayerRef.PlayerRef,
    -- | Which zones this one instruction looks through (CR 701.23a), all of
    -- them owned by `owner` -- Delivery Moogle's "your library and/or
    -- graveyard".
    --
    -- A Set rather than one Zone, and rather than a list of searches: the card
    -- prints ONE instruction with one count over the zones it names, so its
    -- searcher is asked once, over the union -- a list of searches would ask
    -- twice and cap twice. A Set rather than an
    -- ordered NonEmpty because CR 701.23a orders nothing within a search --
    -- "library and/or graveyard" and "graveyard, hand, and library" differ only
    -- in membership.
    --
    -- The zone is what decides whether a find can be declined: CR 701.23b/c/d
    -- are each scoped to a HIDDEN zone, and CR 400.2 makes only the library and
    -- the hand hidden, so a search of a graveyard must find whatever it can even
    -- where the same search of a library need not (CR 701.23b's Splinter
    -- example).
    --
    -- The zones the card NAMES, not the ones looked through: a printed "and/or"
    -- (`andOr`) makes that a choice the searcher is asked on resolution, and
    -- this set is what Parun.Types.Prompt.ChooseSearchZones offers them.
    zones :: Set.Set Zone.Zone,
    -- | Whether the instruction also looks through the cards `owner` owns
    -- outside the game (CR 701.23j) -- Invasion of Arcavios's "your library,
    -- graveyard, and/or outside the game".
    --
    -- A Bool beside `zones` rather than a member of it: CR 400.11 says outside
    -- the game is not a zone. The printed "and/or" still offers it beside them
    -- (Parun.Types.SearchPlace), and the one count covers the union.
    outsideTheGame :: Bool,
    -- | How many cards the search may find, or 'Nothing' where the printed
    -- instruction states no count at all -- Extirpate's "all cards", or, beside
    -- `upTo`, Mana Severance's "any number of land cards". Read once per
    -- searcher, Filter.HeldByRecipient and PlayerRef.Candidate naming them:
    -- Winds of Abandon's "for each creature exiled this way, its controller
    -- searches".
    --
    -- A Maybe rather than a Quantity arm: CR 701.23a's find is bounded by what
    -- the zone holds, and "any number" is the ABSENCE of a count rather than a
    -- count that evaluates to something. Parun.Engine.Quantity.evaluateFor
    -- already answers Nothing for a quantity it cannot evaluate, which the
    -- search turns into a cap of zero, so an unbounded arm there would be
    -- indistinguishable from an unevaluable one at every other call site.
    --
    -- "All" does not mean mandatory everywhere. CR 701.23b still governs a
    -- hidden zone searched for a stated quality, so Extirpate may leave a match
    -- in the library or hand, though never in the graveyard (CR 701.23b's
    -- Splinter example).
    quantity :: Maybe Quantity.Quantity,
    filter :: Filter.Filter Keyword.Keyword,
    -- | CR 701.23h: the descriptions of several search instructions before one
    -- shuffle, looked for in ONE search, each found card matched to a distinct
    -- one -- Gem of Becoming's "an Island card, a Swamp card, and a Mountain
    -- card". Every found card also matches `filter`, and `quantity` still counts
    -- them. Empty for an instruction of one description, which `filter` alone
    -- states.
    --
    -- A constraint on the found SET, like `differentIn`: Underground Sea may
    -- answer for the Island or the Swamp, and a second Island card for
    -- neither once the first has taken the Island.
    descriptions :: Seq.Seq (Filter.Filter Keyword.Keyword),
    -- | Whether the printed instruction says "up to", making the quantity a
    -- ceiling the searcher chooses within rather than one they must fill.
    --
    -- Not derivable from `filter`. CR 701.23b already lets a search STATING A
    -- QUALITY find fewer or none, so Explosive Vegetation's "up to two basic
    -- land cards" needs no flag; CR 701.23d then forces a search for a bare
    -- quantity, Extract's "a card". Denying Wind's "up to seven cards" is the
    -- third case the other two fields cannot express: a bare quantity the card
    -- nonetheless makes optional, which CR 701.23d does not reach because the
    -- search is not "simply for a quantity of cards".
    --
    -- A Bool beside the Quantity rather than a Quantity arm: "up to" is a
    -- permission attached to a count, not a different count. Beside no count it
    -- is "any number of", against "all": the permission holds in a public zone
    -- too, where "all" leaves nothing to decline -- Surgical Extraction against
    -- Extirpate.
    upTo :: Bool,
    destination :: SearchDestination.SearchDestination,
    -- | CR 122.6: the counters a found card enters the battlefield with, said by
    -- the search's own sentence -- Vision Quest's "put it onto the battlefield
    -- with X additional +1/+1 counters on it". EntryRiders.counters' shape and
    -- reading, frozen once on resolution (CR 608.2h); empty for every other
    -- search. Battlefield destinations only, which Parun.EffectLintSpec fences.
    counters :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Quantity.Quantity,
    -- | CR 110.2a's "unless the effect states otherwise": whose control a found
    -- card enters the battlefield under -- Yavimaya Dryad's "under target
    -- player's control" -- or 'Nothing' for the searcher, who is the player the
    -- instruction has put it there (Tempt with Discovery's opponents), where an
    -- EntryRiders' default is the resolving controller. BattlefieldTapped only,
    -- never beside outsideTheGame, and only a named player's control
    -- (EntryController.Stated (Just _)), which Parun.EffectLintSpec fences.
    under :: Maybe EntryController.EntryController,
    -- | The object or player this one instruction fixes for CR 701.3a -- the
    -- "it" in Auratouched Mage's "an Aura card that could enchant it", the "that
    -- creature" in Sovereigns of Lost Alara's, the "that player" in Curse of
    -- Misfortunes' (CR 303.4b) -- named as a slot the resolution has bound, or
    -- 'Nothing' for the ability's own source, which is what every card saying
    -- "it" of itself means.
    --
    -- ONE field for both halves of the sentence, read by
    -- Filter.CanAttachToSubject in `filter` and by the attaching arms of
    -- `destination` alike: a card prints one "that creature" and says it twice,
    -- so a search whose filter asked after one object and whose destination
    -- attached to another would be a card nobody printed.
    --
    -- A Maybe rather than a ref type: the host here is ONE object or player,
    -- and the two things a printed search can mean by it are its own source (CR
    -- 113.7) and a slot its trigger or an earlier clause bound (CR 608.2c) --
    -- Effect.BindPlayers' slot, for a player. A slot naming one object is that
    -- object, else one player that player; naming neither, or more than one,
    -- leaves the question unanswerable, which the arm reads as a search that
    -- finds nothing.
    subject :: Maybe SlotName.SlotName,
    -- | CR 608.2c: the slot the found cards are bound to, as the incarnations
    -- the destination minted (CR 400.7), so a later clause or a delayed ability
    -- can say "that card" -- Grinning Totem's "you may play that card".
    slot :: Maybe SlotName.SlotName,
    -- | CR 608.2c: the slot just the cards found in a hand are bound to, as `slot`
    -- binds, for "each card exiled from their hand this way". A slot rather than
    -- a Filter: only this resolution ever asks. The hand alone: MTGJSON dump of
    -- 2026-10-26, text "Search" with "from (their|your) (hand|graveyard|library)
    -- this way", finds no card asking after another zone.
    handSlot :: Maybe SlotName.SlotName,
    -- | CR 608.2c: the slot bound to each player whose library this search,
    -- or an earlier one of the resolution binding it, really looked through (CR
    -- 101.2), for a later clause's "If you search your
    -- library this way": Aether Searcher's shuffle (Effect.Shuffle over it),
    -- Prishe's Wanderings' reflexive.
    librarySlot :: Maybe SlotName.SlotName,
    -- | What no two found cards may share -- Gifts Ungiven's "with different
    -- names" (CR 201.2b), Threats Undetected's "with different powers". A
    -- constraint on the found SET, which no per-card filter can state.
    differentIn :: Set.Set DifferentIn.DifferentIn,
    -- | Whether the printed count says "exactly" -- Burning-Rune Demon's
    -- "exactly two cards ... that have different names" -- which takes away CR
    -- 701.23b's permission to find fewer (CR 101.1). A library short of such
    -- cards still gives as many as it can (CR 609.3). Never set beside `upTo`.
    exactly :: Bool,
    -- | Whether the printed places are joined by "and/or" -- Delivery Moogle's
    -- "your library and/or graveyard" -- so the searcher picks which of them to
    -- look through (Parun.Types.Prompt.ChooseSearchZones), or by "and", Ancient
    -- Vendetta's "graveyard, hand, and library", which looks through every one
    -- (CR 701.23a). Its shuffle, where the destination has one, is the printed
    -- "If you search your library this way, shuffle", which every such card says
    -- (Parun.EffectLintSpec).
    andOr :: Bool,
    -- | The cards of the library the instruction looks through in place of
    -- the whole (CR 701.23a) -- Assemble the Team's "the top third of your
    -- library, rounded up", Phyrexian Portal's "the other pile" -- or
    -- 'Nothing' for a search of all of it. Only the library is narrowed, as
    -- Parun.Types.PlayerEffect.SearchesTopOfLibraries narrows it from outside.
    portion :: Maybe SearchPortion.SearchPortion,
    -- | Who picks the found cards among the matches: the searcher, or chance,
    -- for Enigma Sphinx Avatar's "a colored artifact card chosen at random",
    -- still a search (CR 701.23a), so what replaces or forbids one (Aven
    -- Mindcensor, Stranglehold) reaches it. At random, CR 701.23b's permission
    -- to find fewer is still the searcher's: they say how many, chance says
    -- which.
    --
    -- Unprinted: a random find beside descriptions, differentIn, exactly or
    -- outsideTheGame. Parun.Codec.Search refuses it.
    selection :: CardSelection.CardSelection,
    -- | The most the found cards' weights may sum to (CR 608.2d) -- Protean
    -- Hulk's "any number of creature cards with total mana value 6 or less" --
    -- or 'Nothing' for a search that caps no total. A constraint on the found
    -- SET, like `differentIn`, each card weighed where it is searched for.
    --
    -- Unprinted: a total beside a random selection, `exactly`,
    -- `outsideTheGame`, `descriptions` or `differentIn`, or without `upTo`.
    -- Parun.Codec.Search refuses it.
    total :: Maybe TotalCap.TotalCap,
    -- | What the found cards must hold in common, if anything -- Myriad
    -- Landscape's "up to two basic land cards that share a land type" (CR
    -- 205.3i). Parun.Types.CardsFromHand's field, for its reason; one card
    -- found alone has nothing to share with, so it stands.
    --
    -- Unprinted: a sharing beside a random selection, `exactly`,
    -- `outsideTheGame`, `descriptions`, `differentIn` or `total`, or without
    -- `upTo`. Parun.Codec.Search refuses it.
    sharing :: Maybe Trait.Trait
  }
  deriving (Eq, Ord, Show)
