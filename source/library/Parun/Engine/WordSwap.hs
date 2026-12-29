{-# LANGUAGE Safe #-}

-- CR 612.1's word swap over a Filter, a keyword, a cost and a counter kind,
-- each of which can hold the others. Apart from Parun.Engine.Filter because
-- Parun.Engine.Keyword, which that module reads, needs it too.
module Parun.Engine.WordSwap where

import qualified Data.Functor.Identity as Identity
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.TextWord as TextWord
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.WhichCounters as WhichCounters

-- CR 612.1: swap subtype and colour words wherever they appear in a Filter, a
-- Filter carried by an effect being part of the object's text.
--
-- Every other atom names a card type, a supertype, a number, a relation, a
-- status, a designation, a slot, or a keyword FAMILY, none of which a text
-- changer's word families name (Parun.Types.WordFamily). Magical Hack turns a
-- swampwalk into an islandwalk, but "creature with landwalk" still reads
-- landwalk afterwards. CR 612.2 keeps a card name whole even where it holds
-- such a word, which is why HasName and HasNameOriginallyPrintedIn stand.
--
-- CR 612.2's family gate needs no check on the HasSubtype arm: the family the
-- word is used as IS the family it belongs to, and TextWord.subtypeAfter's
-- lookup is exact.
rewrite :: [(TextWord.TextWord, TextWord.TextWord)] -> Filter.Filter Keyword.Type.Keyword -> Filter.Filter Keyword.Type.Keyword
rewrite pairs predicate = case predicate of
  Filter.HasSubtype s -> Filter.HasSubtype (TextWord.subtypeAfter pairs s)
  -- CR 612.2's colour word used as a colour word: "black creature", and the
  -- "black" in "nonblack" under a Not, as Mind Bend's reminder text says.
  Filter.HasColor c -> Filter.HasColor (TextWord.colorAfter pairs c)
  -- Stopped, which is the atom's whole point: a colour the card never writes
  -- as a word is none CR 612.2 can swap. The scenario "CR 702.16h / 612.2 a
  -- Sleight of Mind on Spectra Ward leaves its protection from each color
  -- whole" proves it.
  Filter.Unwritten _ -> predicate
  -- Untouched for Quantity.TimesPaid's reason (Parun.Engine.Projection.Rewrite).
  Filter.Paid _ -> predicate
  Filter.EnteredUsing _ -> predicate
  _ ->
    Identity.runIdentity $
      Children.filterChildren
        (Children.descending (Identity.Identity . rewrite pairs))
          { Children.keyword = Identity.Identity . rewriteKeyword pairs,
            Children.colorWord = Identity.Identity . TextWord.colorAfter pairs
          }
        predicate

-- CR 612.1's word swap inside a COUNTER KIND: CR 122.1b's keyword counter
-- carries a keyword, and every other kind names no word to swap. Exhaustive, so
-- a later kind carrying a word fails to compile here.
rewriteCounterKind :: [(TextWord.TextWord, TextWord.TextWord)] -> CounterKind.CounterKind Keyword.Type.Keyword -> CounterKind.CounterKind Keyword.Type.Keyword
rewriteCounterKind pairs kind = case kind of
  CounterKind.Keyword k -> CounterKind.Keyword (rewriteKeyword pairs k)
  CounterKind.PlusOnePlusOne -> kind
  CounterKind.MinusOneMinusOne -> kind
  CounterKind.Loyalty -> kind
  CounterKind.Lore -> kind
  CounterKind.Defense -> kind
  CounterKind.Time -> kind
  CounterKind.Age -> kind
  CounterKind.Fade -> kind
  CounterKind.Shield -> kind
  CounterKind.Finality -> kind
  CounterKind.Stun -> kind
  CounterKind.Level -> kind
  CounterKind.Hone -> kind
  CounterKind.UnsafePowerToughness _ _ -> kind
  -- CR 612.1 swaps a WORD, and this pair is a TextWord's. A counter's name is
  -- Text and never a TextWord, so no word swap can reach inside one --
  -- not an oversight, and the reason this stays exhaustive rather than becoming
  -- a wildcard.
  CounterKind.Named _ -> kind

-- CR 612.1's word swap INSIDE a keyword: the land type in swampwalk is a word
-- in the text box (CR 702.14a).
--
-- Children.keywordChildren's descent: every Filter a keyword prints takes
-- `rewrite`, which changes only a HasSubtype land type among CR 702.14c's
-- shapes, so artifact landwalk comes back unchanged and snow swampwalk keeps
-- its Snow. Every Cost takes rewriteCost, and a count's counter kind
-- rewriteCounterKind. A gift's creature type is CR 612.2a's word naming the
-- token
-- (docs/decisions/what-a-gift-does-after-a-text-change-swaps-its-creature-type.md).
--
-- Left as written: backup's printed abilities, compared against the COPIABLE
-- keywords (CR 707.2) that no text change reaches; a count's scope and player,
-- which hold no word. Every other word a keyword's ability uses is rule 702's
-- own, which no swap reaches (CR 702.1).
rewriteKeyword :: [(TextWord.TextWord, TextWord.TextWord)] -> Keyword.Type.Keyword -> Keyword.Type.Keyword
rewriteKeyword pairs =
  Identity.runIdentity
    . Children.keywordChildren
      Children.keywordLeaves
        { Children.keywordFilter = Identity.Identity . rewrite pairs,
          Children.keywordCounterKind = Identity.Identity . rewriteCounterKind pairs,
          Children.keywordCost = Identity.Identity . rewriteCost pairs,
          Children.keywordSubtype = Identity.Identity . TextWord.subtypeAfter pairs
        }

-- CR 612.1's word swap inside a COST, printed in the text box like any other
-- word: Dark Heart of the Wood's "Sacrifice a Forest:". Fixing it here is
-- enough for the payment, the ability on the stack having the text of the one
-- that created it (CR 602.2a). A CR 118.12 cost takes the same descent, through
-- Parun.Engine.Projection.Rewrite.rewritePayGate.
--
-- The MANA part is left alone: a mana symbol is not a land type word (CR
-- 612.2).
--
-- Children.costChildren's descent: every Filter a component holds takes
-- `rewrite`, and every counter kind rewriteCounterKind. A tally's colour is a
-- word outside both: Baron Helmut Zemo's "black mana symbols". So are a token's
-- colour and creature type, the latter naming it (CR 612.2a): Varchild's
-- War-Riders' "red Survivor" (its varchilds-war-riders/a-sleighted-* and
-- an-evolved-* scenarios).
--
-- Of the Filter positions only Sacrifice has a producer (Dark Heart of the
-- Wood, Lithophage), so no test can falsify the others.
rewriteCost :: [(TextWord.TextWord, TextWord.TextWord)] -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
rewriteCost pairs = Identity.runIdentity . Children.costChildren (costRewrites pairs)

-- rewriteCounterKind over the kind a counter removal names, where it names one.
rewriteWhichCounters :: [(TextWord.TextWord, TextWord.TextWord)] -> WhichCounters.WhichCounters Keyword.Type.Keyword -> WhichCounters.WhichCounters Keyword.Type.Keyword
rewriteWhichCounters pairs which = case which of
  WhichCounters.OfKind kind -> WhichCounters.OfKind (rewriteCounterKind pairs kind)
  WhichCounters.OfAnyKind -> which

-- rewriteCost over one component, for a component added to a cost rather than
-- printed in one.
rewriteComponent :: [(TextWord.TextWord, TextWord.TextWord)] -> CostComponent.CostComponent Keyword.Type.Keyword -> CostComponent.CostComponent Keyword.Type.Keyword
rewriteComponent pairs = Identity.runIdentity . Children.costComponentChildren (costRewrites pairs)

-- The visitors rewriteCost and rewriteComponent share.
costRewrites :: [(TextWord.TextWord, TextWord.TextWord)] -> Children.CostChildren Keyword.Type.Keyword Identity.Identity
costRewrites pairs =
  Children.costLeaves
    { Children.costFilter = Identity.Identity . rewrite pairs,
      Children.costCounterKind = Identity.Identity . rewriteCounterKind pairs,
      Children.costColor = Identity.Identity . TextWord.colorAfter pairs,
      Children.costSubtype = Identity.Identity . TextWord.subtypeAfter pairs
    }
