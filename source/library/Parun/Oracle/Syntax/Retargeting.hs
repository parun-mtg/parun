{-# LANGUAGE Safe #-}

-- | Target spells and abilities on the stack (CR 115.1), and new targets for
-- them (CR 115.7).
module Parun.Oracle.Syntax.Retargeting where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeCount as ChangeCount
import qualified Parun.Types.ChangeTargets as ChangeTargets
import qualified Parun.Types.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

type Effect = Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)

-- | "Target activated or triggered ability you control from an artifact source".
targetAbility :: Grammar SlotName.SlotName
targetAbility =
  let yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      criteria = ActivationCriteria.MkActivationCriteria {ActivationCriteria.whichKind = Nothing, ActivationCriteria.whichLoyalty = Nothing, ActivationCriteria.grantedBy = Nothing, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False}
      activated = Filter.IsActivatedAbility criteria
      loyal = Filter.IsActivatedAbility criteria {ActivationCriteria.whichLoyalty = Just LoyaltyKind.LoyaltyAbility}
      kinds, whose, sources, single :: Grammar [Noun.Conjunct]
      kinds = Grammar.choice [Grammar.exactly "activated or triggered ability" [], Grammar.exactly "triggered ability" [Filter.Not activated], Grammar.exactly "activated ability" [activated], Grammar.exactly "loyalty ability of a planeswalker" [loyal, Filter.FromSource (Filter.HasCardType CardType.Planeswalker)]]
      whose = Grammar.choice [Grammar.exactly "" [], Grammar.exactly " you control" [yours], Grammar.exactly " you don't control" [Filter.Not yours]]
      sources = Grammar.choice [Grammar.exactly "" [], Grammar.embed (pure . Filter.FromSource) (\fs -> case fs of [Filter.FromSource f] -> Just f; _ -> Nothing) (Grammar.before " from " (Cost.articled Noun.Source))]
      single = Grammar.choice [Grammar.exactly "" [], Grammar.exactly " with a single target" [Reference.singly]]
      make (((k, w), f), a) = let fs = k <> w <> f <> a in TargetSlot.required Pool.Abilities (if Foldable.null fs then Nothing else Just (Noun.conjunction fs))
      match t = do
        let fs = foldMap Noun.conjuncts (TargetSlot.filter t)
            own f = Foldable.elem f [activated, Filter.Not activated, loyal]
            (ks, others) = if Foldable.elem loyal fs then ([loyal, Filter.FromSource (Filter.HasCardType CardType.Planeswalker)], fs List.\\ [loyal, Filter.FromSource (Filter.HasCardType CardType.Planeswalker)]) else List.partition own fs
            (ws, rest) = List.partition (\f -> f == yours || f == Filter.Not yours) others
            (as, froms) = List.partition (== Reference.singly) rest
        Monad.guard (TargetSlot.pool t == Pool.Abilities)
        Just (((ks, ws), froms), as)
      after_ = Reference.noting (\_ s -> s {Scope.called = [Text.pack "ability"]})
   in after_ . Reference.naming Parun.Oracle.Filter.Singular . Reference.announced $
        Grammar.embed make match (Grammar.before "target " (Grammar.both (Grammar.both (Grammar.both kinds whose) sources) single))

-- | "Target spell or ability", said to target such things, or "target activated
-- ability, triggered ability, or legendary spell".
targetEither :: Grammar Noun.Conjunct -> Grammar SlotName.SlotName
targetEither what =
  let slot = TargetSlot.required Pool.SpellsAndAbilities
      either_ = Grammar.partial (Just . slot) (\t -> Monad.guard (t == slot (TargetSlot.filter t)) *> Just (TargetSlot.filter t))
      mixed = Grammar.partial (\f -> Monad.guard (f /= Filter.And []) *> Just (slot (Just (Filter.Or [Filter.IsAbility, f])))) (\t -> case TargetSlot.filter t of Just (Filter.Or [Filter.IsAbility, f]) | t == slot (TargetSlot.filter t) -> Just f; _ -> Nothing)
   in Reference.noting (\_ s -> s {Scope.called = [Text.pack "spell or ability"]}) . Reference.naming Parun.Oracle.Filter.Singular . Reference.announced . Grammar.before "target " $
        Grammar.choice
          [ either_ (Grammar.before "spell or ability" (Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id what])),
            mixed (Grammar.before "activated ability, triggered ability, or " (Noun.filtered (Noun.phrase Noun.Spell Parun.Oracle.Filter.Singular))),
            Grammar.exactly "instant spell, sorcery spell, activated ability, or triggered ability" (slot (Just (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery, Filter.IsAbility]))),
            Scope.rarely (either_ (Grammar.exactly "spell, activated ability, or triggered ability" Nothing))
          ]

-- | " that targets a creature you control": what a spell or ability is said to
-- target (CR 115.1). A permanent is on the battlefield (CR 109.2).
aims :: Grammar Noun.Conjunct
aims =
  Grammar.before " that targets " $
    Grammar.choice
      [ Grammar.exactly "you" (Filter.TargetsPlayer PlayerRelation.You),
        Grammar.exactly "a player" (Filter.TargetsPlayer PlayerRelation.AnyPlayer),
        Grammar.exactly Reference.self Filter.TargetsSource,
        permanent,
        aimedAtEither
      ]

-- | "You or a creature you control", of a target.
aimedAtEither :: Grammar Noun.Conjunct
aimedAtEither =
  Grammar.partial
    (\(r, f) -> Just (Filter.Or [Filter.TargetsPlayer r, f]))
    (\f -> case f of Filter.Or [Filter.TargetsPlayer r, g] -> Just (r, g); _ -> Nothing)
    (Grammar.both (Grammar.choice [Grammar.exactly "you or " PlayerRelation.You, Grammar.exactly "an opponent or " PlayerRelation.Opponent]) permanent)

-- | A permanent, of a target.
permanent :: Grammar Noun.Conjunct
permanent =
  let battlefield = Filter.IsInZone Zone.Battlefield
   in Grammar.partial
        (\f -> Just (Filter.TargetsMatching (Noun.conjunction (battlefield : Noun.conjuncts f))))
        (\f -> case f of Filter.TargetsMatching g | Foldable.elem battlefield (Noun.conjuncts g) -> Just (Noun.conjunction (List.delete battlefield (Noun.conjuncts g))); _ -> Nothing)
        (Cost.articled Noun.Permanent)

-- | "With a single target": what a spell or ability is said to target, where one
-- of its targets is to change (CR 115.7a).
atOne :: Grammar Noun.Conjunct
atOne =
  Grammar.choice
    [ Grammar.exactly " with a single target" Reference.singly,
      Grammar.exactly " that targets only a single creature" (Filter.TargetsOnlyOne (Filter.And [Filter.HasCardType CardType.Creature, Filter.IsInZone Zone.Battlefield]))
    ]

-- | What it is said to target alone, however often (CR 115.9c).
alone :: Grammar Noun.Conjunct
alone =
  Grammar.choice
    [ Grammar.exactly (" that targets only " <> Reference.self) (Filter.TargetsOnlyOne Filter.IsSource),
      Grammar.exactly " that targets only a player" (Filter.TargetsOnlyOne (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.AnyPlayer)))
    ]

-- | Whatever on the stack one target is, said to target such things.
targeted :: Grammar Noun.Conjunct -> Grammar SlotName.SlotName
targeted what = Grammar.choice [Reference.targetSpellThat what, targetAbility, targetEither what]

-- | "You may choose new targets for target spell" (CR 115.7d).
choosing :: Grammar Effect
choosing =
  let make r = Effect.ChooseNewTargets (ChooseNewTargets.MkChooseNewTargets r Reference.you)
      stacked = Grammar.choice [targeted (Grammar.choice []), Grammar.admitting (const (/= Target.selfSlot)) (Reference.pronoun "it"), Reference.thatSpell, Reference.thatCalled (const [Text.pack "spell or ability"])]
   in Grammar.embed make (\e -> case e of Effect.ChooseNewTargets c | e == make (ChooseNewTargets.objects c) -> Just (ChooseNewTargets.objects c); _ -> Nothing) (Grammar.before "you may choose new targets for " (Reference.inSlot stacked))

-- | "Change the target of target spell with a single target" (CR 115.7a). What
-- targets one thing alone changes every target alike (CR 115.9c).
changing :: Grammar Effect
changing =
  let make count (r, onto) = Effect.ChangeTargets ChangeTargets.MkChangeTargets {ChangeTargets.objects = r, ChangeTargets.count = count, ChangeTargets.onto = onto, ChangeTargets.barred = [], ChangeTargets.selection = CardSelection.ByChoice}
      saying count verb stacked =
        Grammar.embed
          (make count)
          (\e -> case e of Effect.ChangeTargets c | e == make count (ChangeTargets.objects c, ChangeTargets.onto c) -> Just (ChangeTargets.objects c, ChangeTargets.onto c); _ -> Nothing)
          (Grammar.before verb (Grammar.both (Reference.inSlot stacked) onward))
      onward =
        Grammar.choice
          [ Grammar.exactly "" Nothing,
            Grammar.exactly (" to " <> Reference.self) (Just (RecipientRef.Permanents (ObjectRef.InSlot Target.selfSlot))),
            Grammar.exactly ". the new target must be a player" (Just (RecipientRef.Players (PlayerRef.Relative PlayerRelation.AnyPlayer))),
            Grammar.exactly ". the new target must be a creature" (Just (RecipientRef.Permanents (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature))))
          ]
   in Grammar.choice
        [ saying ChangeCount.Every "change the target of " (targeted atOne),
          saying ChangeCount.EveryAlike "change the target of " (Grammar.choice [Reference.targetSpellThat alone, targetEither alone]),
          Scope.rarely (saying ChangeCount.Every "change the targets of " (targeted (Grammar.choice [])))
        ]
