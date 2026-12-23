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

-- CR 612.1: swap subtype and colour words wherever they appear in a Filter. A text-changing
-- effect reaches any word printed on the object, and a Filter carried by an
-- effect is part of that text -- so this is the shape
-- Parun.Engine.Projection.Rewrite.rewriteModification has, for a Filter. Parun.Engine.Resolve threads one call per Filter-carrying effect
-- arm rather than learning what is inside each one.
--
-- HasSubtype and HasColor are the atoms REWRITTEN here, with every keyword the
-- tree holds (rewriteKeyword) and every other colour word it states (Namor the
-- Sub-Mariner's "blue mana symbols"); every nest is descended into. The rest name a
-- card type, a supertype, a number, a relation, a status, a designation, a
-- slot, or a keyword FAMILY, none of which a text changer's word families name
-- (Parun.Types.WordFamily; CR 612.2's are examples). A family names no word:
-- Magical Hack turning "Swamp" into "Island" turns a swampwalk into an
-- islandwalk, but "creature with landwalk" still reads landwalk afterwards. And
-- CR 612.2 keeps a card name whole even where it holds a colour word or a
-- subtype, which is why HasName and HasNameOriginallyPrintedIn stand.
--
-- CR 612.2's family gate is not restated on the HasSubtype arm, for the reason
-- Parun.Engine.Projection's type-line half gives: a HasSubtype atom may name a
-- word of any family, so the family the word is used as IS the family the word
-- belongs to, and TextWord.subtypeAfter's exact lookup already asks CR 612.2's
-- question.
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

-- CR 612.1's word swap inside a COUNTER KIND. Rewritten THROUGH the kind: CR
-- 122.1b's keyword counter carries a keyword, and rule 612.1 reaches a word
-- inside one exactly as it does in Filter.HasKeyword. Every other kind names no
-- word to swap. Exhaustive rather than a wildcard, so a later kind carrying a
-- word fails to compile here instead of silently keeping the printed one.
--
-- Top-level because Parun.Engine.Projection needs the same rewrite over the
-- counter kinds a replacement effect names (CR 612.1 over CR 604.2's text).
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

-- CR 612.1's word swap INSIDE a keyword. Rule 702 spells some keywords with a
-- word in them: CR 702.14a has landwalk "appear within an object's rules text as
-- '[type]walk'", so the land type in swampwalk is a word in the text box like any
-- other and a text-changing effect reaches it. Magical Hack's own reminder text
-- is that example -- "you may change 'swampwalk' to 'plainswalk'".
--
-- Children.keywordChildren's descent: every Filter a keyword prints takes
-- `rewrite`, which answers CR 702.14a's SECOND clause for free -- of CR
-- 702.14c's shapes only a land type is a HasSubtype atom, so Vectis Gloves'
-- artifact landwalk comes back unchanged and Legions of Lim-Dûl's snow
-- swampwalk has its Swamp swapped and keeps its Snow. Every Cost takes
-- rewriteCost: rule 702 states those costs as part of the keyword, printed in
-- the text box exactly as an activation cost is (Parun.ActivateSpec's Dark
-- Heart of the Wood proves rewriteCost itself), and a count's counter kind
-- rewriteCounterKind. A gift's creature type is CR 612.2a's word naming the token
-- (docs/decisions/what-a-gift-does-after-a-text-change-swaps-its-creature-type.md).
--
-- Left as written: backup's printed abilities, compared against the COPIABLE
-- keywords (CR 707.2) that no text change reaches; a count's scope and player,
-- which hold no word, as rewriteQuantity leaves Count's. Every other word a
-- keyword's ability uses is rule 702's own, which no swap reaches (CR 702.1).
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

-- CR 612.1's word swap inside a COST. CR 118.1 makes a cost "an action or payment
-- necessary to take another action", and the one on an activated ability is
-- printed in the text box that rule 612 reaches -- Dark Heart of the Wood's
-- "Sacrifice a Forest:" is the printing, and a Magical Hack naming Forest turns it
-- into "Sacrifice an Island:". CR 602.2a is why fixing it here is enough for the
-- payment: the ability on the stack "has the text of the ability that created
-- it", so it pays the cost this rewrite produced.
--
-- A CR 118.12 cost offered as a clause resolves is printed in that same text box
-- and takes the same descent -- Lithophage's "unless you sacrifice a Mountain",
-- through Parun.Engine.Projection.Rewrite.rewritePayGate.
--
-- One descent, so the keyword carrier and the ability carrier cannot drift
-- apart.
--
-- The MANA part is left alone and that is CR 612.2 rather than an omission: a mana
-- symbol is a symbol and not a land type word, and "a land type word used as a
-- land type" is the only use of these pairs the rule licenses.
--
-- Children.costChildren's descent: every Filter a component holds takes
-- `rewrite`, and every counter kind rewriteCounterKind (CR 122.1b's keyword
-- counter). A tally's colour is a word outside both: Baron Helmut Zemo's
-- "black mana symbols" is a colour word used as one, devotion's reading (CR
-- 612.2). So are a token's colour and creature type, the latter naming it (CR
-- 612.2a): Varchild's War-Riders' "red Survivor" (its
-- varchilds-war-riders/a-sleighted-* and an-evolved-* scenarios). The rest
-- name a number, or the object the cost is on, and CR 612.2 finds no word in
-- them to swap.
--
-- Of the Filter positions only Sacrifice has a producer: Dark Heart of the Wood
-- on an activation cost, and Lithophage on the cost a trigger offers as it
-- resolves (CR 118.12). No printing pairs any other with a basic land type, so
-- no test can falsify them. Magmatic Insight's "discard a land card" and Hakbal
-- of the Surging Soul's "a land card from your hand" come closest and are still
-- not one -- no text changer's family names the land CARD TYPE
-- (Parun.Types.WordFamily).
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
