{-# LANGUAGE Safe #-}

-- What changes a permanent's status or face (CR 110.5) or shields it (CR 701.19).
module Parun.Oracle.Syntax.Status where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Changing as Changing
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.Transform as Transform
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.Uses as Uses

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | What changes a permanent's status or face (CR 110.5, CR 701.27).
status :: Grammar Effect
status =
  let picks = Reference.forgetting (Grammar.choice [Picking.one, Picking.several])
      suspected slot = Effect.Designate Designate.MkDesignate {Designate.designation = Designation.Suspected, Designate.slot = slot, Designate.value = Nothing}
      minted s = Foldable.elem (Text.pack "token") (Scope.called s)
      suspecting :: Grammar SlotName.SlotName -> Grammar Effect
      suspecting = Grammar.embed suspected (\e -> case e of Effect.Designate d -> Just (Designate.slot d); _ -> Nothing)
   in Grammar.choice
        [ Grammar.embed (Effect.Tap . Tap.plain) (\e -> case e of Effect.Tap t -> Just (Tap.ref t); _ -> Nothing) (Grammar.before "tap " (Grammar.choice [Reference.objects, picks])),
          Grammar.embed (Effect.Untap . Untap.plain) (\e -> case e of Effect.Untap (Untap.MkUntap r Nothing) -> Just r; _ -> Nothing) (Grammar.before "untap " (Grammar.choice [Reference.objects, picks])),
          -- CR 701.35a.
          Grammar.embed Effect.Detain (\e -> case e of Effect.Detain r -> Just r; _ -> Nothing) (Grammar.before "detain " Reference.objects),
          -- CR 701.15a.
          Grammar.embed (\r -> Effect.Goad r Nothing) (\e -> case e of Effect.Goad r Nothing -> Just r; _ -> Nothing) (Grammar.before "goad " Reference.objects),
          Grammar.embed (Effect.Transform . Transform.plain) (\e -> case e of Effect.Transform (Transform.MkTransform r Nothing) -> Just r; _ -> Nothing) (Grammar.before "transform " (Grammar.choice [Reference.inSlot (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.targetPermanent Oracle.Filter.Singular]), Reference.every "all " Oracle.Filter.Plural, picks])),
          -- CR 701.28a, CR 710.4.
          Grammar.embed Effect.Convert (\e -> case e of Effect.Convert r -> Just r; _ -> Nothing) (Grammar.before "convert " (Reference.inSlot (Reference.again Reference.source (Reference.pronoun "it")))),
          Grammar.embed Effect.Flip (\e -> case e of Effect.Flip r -> Just r; _ -> Nothing) (Grammar.before "flip " (Reference.inSlot (Reference.again Reference.source (Reference.pronoun "it")))),
          -- CR 708.7.
          Grammar.embed Effect.TurnFaceUp (\e -> case e of Effect.TurnFaceUp r -> Just r; _ -> Nothing) (Grammar.mentioning " face up" (Grammar.before "turn " (Grammar.after (Reference.inSlot (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.targetPermanent Oracle.Filter.Singular])) " face up"))),
          -- CR 723.3a.
          Grammar.embed
            (\slot -> Effect.Designate Designate.MkDesignate {Designate.designation = Designation.Prepared, Designate.slot = slot, Designate.value = Nothing})
            (\e -> case e of Effect.Designate d -> Just (Designate.slot d); _ -> Nothing)
            (Grammar.after (Reference.again Reference.source (Reference.pronoun "it")) " becomes prepared"),
          Grammar.embed (regenerate . matching) regenerated (Grammar.before "regenerate " (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.targetPermanent Oracle.Filter.Singular])),
          -- CR 701.60a.
          suspecting (Grammar.before "suspect " (Grammar.choice [Grammar.admitting (\s _ -> not (minted s)) (Reference.again Reference.source (Reference.pronoun "it")), Reference.that, Reference.targetPermanent Oracle.Filter.Singular])),
          -- A token just made may be several (CR 614.1a), and each is suspected.
          Grammar.embed (hosted "suspect" suspected) (\e -> case e of Effect.ForEach f -> Just (ForEach.ref f); _ -> Nothing) (Grammar.before "suspect " (Grammar.admitting (\s _ -> minted s) (Reference.inSlot (Reference.pronoun "it")))),
          Grammar.embed (hosted "creature" suspected) (\e -> case e of Effect.ForEach f -> Just (ForEach.ref f); _ -> Nothing) (Grammar.before "suspect " Reference.hosting),
          Grammar.embed (hosted "regenerated" (regenerate . Just . Filter.IsBound)) (\e -> case e of Effect.ForEach f -> Just (ForEach.ref f); _ -> Nothing) (Grammar.before "regenerate " Reference.host)
        ]

-- | What is done to the host, named as this resolves (so that a regeneration
-- shield, say, stays on it).
hosted :: String -> (SlotName.SlotName -> Effect) -> ObjectRef.ObjectRef -> Effect
hosted name does ref =
  let slot = SlotName.MkSlotName (Text.pack name)
   in Effect.ForEach
        ForEach.MkForEach
          { ForEach.ref = ref,
            ForEach.members = LoopMembers.Every,
            ForEach.slot = slot,
            ForEach.body = Seq.singleton (does slot),
            ForEach.individually = False,
            ForEach.payGate = Nothing,
            ForEach.outcomes = Map.empty,
            ForEach.order = LoopOrder.Apnap
          }

-- | A regeneration shield (CR 701.19), whose filter names any permanent but the
-- source.
regenerate :: Maybe Noun.Conjunct -> Effect
regenerate f =
  Effect.Replace
    Replace.MkReplace
      { Replace.duration = Duration.UntilEndOfTurn,
        Replace.uses = Uses.Once,
        Replace.origin = ReplacementOrigin.Other,
        Replace.condition = Nothing,
        Replace.effect = ReplacementEffect.DestructionR DestructionR.MkDestructionR {DestructionR.matching = f, DestructionR.rewrite = DestructionRewrite.Regenerate Seq.empty}
      }

matching :: SlotName.SlotName -> Maybe Noun.Conjunct
matching slot = if slot == Target.selfSlot then Nothing else Just (Filter.IsBound slot)

regenerated :: Effect -> Maybe SlotName.SlotName
regenerated e = case e of
  Effect.Replace r | ReplacementEffect.DestructionR d <- Replace.effect r -> case DestructionR.matching d of
    Nothing -> Just Target.selfSlot
    Just (Filter.IsBound slot) -> Just slot
    _ -> Nothing
  _ -> Nothing

-- | "You may tap or untap target creature", "tap or untap target creature" (CR
-- 701.26): one or the other, each of two clauses from the place given on being in
-- place of the other.
turning :: Natural.Natural -> Grammar [Clause.Clause Card.Card Ability]
turning place =
  let index = ClauseIndex.MkClauseIndex
      instead how n e = (Sentence.clause how Nothing [e]) {Clause.orElse = Just OrElse.MkOrElse {OrElse.siblings = Set.singleton (index n), OrElse.chooser = Reference.you, OrElse.villainous = False, OrElse.selection = CardSelection.ByChoice, OrElse.count = 1, OrElse.drafted = False, OrElse.forEach = Nothing}}
      make how r = [instead how (place + 1) (Effect.Tap (Tap.plain r)), instead how place (Effect.Untap (Untap.plain r))]
      match cs = case cs of
        [_, c] | [Effect.Untap (Untap.MkUntap r Nothing)] <- Sentence.effects c -> Just r
        _ -> Nothing
      turned how opening = Grammar.embed (make how) match (Grammar.before opening (Reference.inSlot (Grammar.choice [Reference.that, Reference.pronoun "it", Reference.targetPermanent Oracle.Filter.Singular])))
   in Grammar.choice [turned Sentence.may "you may tap or untap ", turned Optionality.Mandatory "tap or untap "]

-- | "Target creature gets +1/+1 and gains your choice of deathtouch or lifelink
-- until end of turn", "creatures you control perpetually gain your choice of
-- menace or haste" (CR 608.2d): so many clauses from the place given on, all but
-- what the words say first in place of one another.
elected :: Natural.Natural -> Natural.Natural -> Grammar [Clause.Clause Card.Card Ability]
elected place size =
  let modify r d m = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = d, ModifyTarget.modification = m, ModifyTarget.ref = r, ModifyTarget.each = Nothing}
      plain e = Sentence.clause Optionality.Mandatory Nothing [e]
      make ((r, (before, options)), d) =
        let first = fmap (plain . modify r d) (Foldable.toList before)
            from = place + List.genericLength first
            numbered = zip (fmap ClauseIndex.MkClauseIndex [from ..]) (fmap (plain . modify r d) options)
            instead (at, c) = c {Clause.orElse = Just OrElse.MkOrElse {OrElse.siblings = Set.delete at (Set.fromList (fmap fst numbered)), OrElse.chooser = Reference.you, OrElse.villainous = False, OrElse.selection = CardSelection.ByChoice, OrElse.count = 1, OrElse.drafted = False, OrElse.forEach = Nothing}}
            cs = first <> fmap instead numbered
         in Monad.guard (List.genericLength cs == size) *> Just cs
      match cs = do
        ms@(m : _) <- traverse (\c -> case Sentence.effects c of [Effect.ModifyTarget m] -> Just m; _ -> Nothing) cs
        let said = ((ModifyTarget.ref m, case fmap ModifyTarget.modification ms of x@(Modification.ModifyPowerToughness _) : rest -> (Just x, rest); xs -> (Nothing, xs)), ModifyTarget.duration m)
        Monad.guard (make said == Just cs)
        Just said
      keywords = Grammar.partial (Just . fmap Modification.GainKeyword) (traverse Becoming.keywordOf) (Grammar.listed "or" Syntax.Keyword.keyword)
      lost = Grammar.partial (Just . fmap Becoming.lost) (traverse Becoming.losable) (Grammar.listed "or" Syntax.Keyword.keyword)
      verb =
        Grammar.choice
          [ Grammar.both (Grammar.exactly " gains your choice of " Nothing) keywords,
            Grammar.both (Grammar.exactly " loses your choice of " Nothing) lost,
            Grammar.both (Grammar.partial (Just . Just) id (Grammar.before " gets " (Grammar.after Changing.resizing " and gains your choice of "))) keywords
          ]
      whole = Grammar.both (Reference.subject Oracle.Filter.Singular) verb
      flipped = Grammar.partial (\(d, x) -> Just (x, d)) (\(x, d) -> Just (d, x)) (Grammar.both Time.leading whole)
      -- Digital-only, and kept from zone to zone.
      perpetual number words_ = Grammar.both (Grammar.both (Reference.subject number) (Grammar.both (Grammar.exactly words_ Nothing) keywords)) (Grammar.exactly "" Duration.Perpetual)
      -- What a spell gains it keeps (CR 400.7a).
      kept = Grammar.admitting (\s _ -> Foldable.elem (Text.pack "spell") (Scope.called s)) (Grammar.both whole (Grammar.exactly "" Duration.Indefinite))
   in Grammar.whereSaid [" your choice of "] . Grammar.partial make match $
        Grammar.choice
          [ Grammar.both whole Time.trailing,
            perpetual Oracle.Filter.Singular " perpetually gains your choice of ",
            perpetual Oracle.Filter.Plural " perpetually gain your choice of ",
            kept,
            Scope.rarely flipped
          ]
