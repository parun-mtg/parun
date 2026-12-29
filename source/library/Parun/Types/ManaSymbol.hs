{-# LANGUAGE Safe #-}

module Parun.Types.ManaSymbol where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.HybridPhyrexian as HybridPhyrexian
import qualified Parun.Types.ManaType as ManaType

-- | CR 107.4.
data ManaSymbol
  = Generic Natural.Natural
  | OfType ManaType.ManaType
  | -- | CR 107.4e: a symbol payable with either of two mana types ({W/U}).
    --
    -- ONE MANA PER SYMBOL, whichever half. CR 107.4e's other half -- the
    -- monocolored hybrid {2/B} -- is MonocoloredHybrid below instead, because it
    -- is the one symbol two mana can pay. Phyrexian (CR 107.4f) is separate for a
    -- different reason again: it can be paid with life rather than mana at all.
    --
    -- A pair rather than a Set, so the printed order survives a round trip. The
    -- two are ALTERNATIVES, so order carries no meaning beyond presentation, and
    -- `Hybrid t t` is degenerate rather than illegal -- it simply means `OfType
    -- t`, and no card prints one.
    Hybrid Hybrid.Hybrid
  | -- | CR 107.4e: {2/B}, payable with either one mana of the stated type or two
    -- mana of any type.
    --
    -- The {2/X} shape ONLY, and the generic half is always two -- CR 107.4's
    -- numeric monocolored hybrids are exactly {2/W}, {2/U}, {2/B}, {2/R} and {2/G},
    -- so the number is fixed here rather than carried, and a {3/B} that no card
    -- prints stays unsayable.
    --
    -- NARROWER THAN THE RULE'S NAME: CR 107.4's monocolored hybrid list also
    -- holds {C/W}..{C/G}, which one mana pays either way and which no card in the
    -- pool uses. This constructor is not where those go.
    --
    -- The one symbol two mana can pay, so it breaks the one-supply-per-demand
    -- shape. Parun.Engine.Mana.resolutions absorbs it by enumerating CR 601.2b's
    -- nonhybrid equivalent costs above the search, so each symbol is still paid
    -- one way at a time.
    MonocoloredHybrid ManaType.ManaType
  | -- | CR 107.4f: payable either with one mana of its colour or by paying 2
    -- life (Mutagenic Growth). A Color and not a ManaType, all the Phyrexian
    -- symbols being COLORED; the OBJECT is that colour however it was paid for
    -- (CR 202.2d).
    --
    -- Parun.Engine.Mana's cost resolution carries an amount of LIFE alongside
    -- its demands (CR 119.4). WHICH way is taken is the player's, announced
    -- before the cost is paid (CR 118.13a-c).
    Phyrexian Color.Color
  | -- | CR 107.4f's second half: {G/U/P}, payable with one mana of either of
    -- its component colours or by paying 2 life (Tamiyo, Compleated Sage),
    -- whose object is BOTH colours however it was paid for (CR 202.2d).
    --
    -- ANNOUNCED IN TWO STEPS, where CR 601.2b asks one question:
    -- Prompt.AnnouncePhyrexianPayment and Prompt.AnnounceHybridHalf, each
    -- filtered by payability, so the reachable announcements are the rule's
    -- three and no more (Parun.Engine.Mana.announce).
    HybridPhyrexian HybridPhyrexian.HybridPhyrexian
  | -- | CR 107.4h: {S} in a cost, payable with one mana of any type produced by
    -- a snow source (Icehide Golem). Neither a ManaType nor a Generic 1:
    -- generic-mana reductions do not affect it, and its payability turns on how
    -- a mana was PRODUCED (Parun.Types.ProductionTag.Supertype).
    --
    -- {S} spent to pay a cost, as a card's text asks it, is
    -- Parun.Types.Quantity.TagWasSpent; adding {S} (CR 106.11) is
    -- Parun.Types.ManaProduction.SnowSymbol; and a reduction BY {S} (CR 118.7g)
    -- is reducingGenericOf in Parun.Engine.CostAdjustments.
    Snow
  | -- | CR 107.3 / 601.2b: the {X} symbol in a cost. Contributes the chosen value
    -- of X once chosen (0 before, for the CR 601.2b castability floor and for a
    -- mana value off the stack, CR 202.3e).
    Variable
  | -- | CR 601.2h / 609.4b: one generic mana of a total cost's confined X, paid
    -- only by mana actually of one of these types, if any (Parun.Engine.Cost.splitX).
    --
    -- Unprinted: a printed cost never says this, so Parun.CardSpec's "no card
    -- writes a confined X symbol, or an endless one" keeps it out of card data.
    ConfinedX (Set.Set ManaType.ManaType)
  | -- | CR 118.3 / 605.3a: any number of this symbol, which only a mana ability
    -- costing nothing pays (Parun.Engine.Mana.sourceEndless): what asks whether an
    -- amount of mana has a greatest payable value.
    --
    -- Unprinted: a printed cost never says this, so Parun.CardSpec's "no card
    -- writes a confined X symbol, or an endless one" keeps it out of card data.
    Endless ManaSymbol
  deriving (Eq, Ord, Show)
