{-# LANGUAGE Safe #-}

-- Preventing and redirecting damage as an instruction: "Prevent the next 3
-- damage that would be dealt to any target this turn" (CR 615.1, CR 614.9).
module Parun.Oracle.Syntax.Prevention where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Damage as Damage
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Card as Card
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.NextDamageInstance as NextDamageInstance
import qualified Parun.Types.NextDamageOutcome as NextDamageOutcome
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PreventAllDamage as PreventAllDamage
import qualified Parun.Types.PreventNextDamage as PreventNextDamage
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RedirectDamage as RedirectDamage
import qualified Parun.Types.RedirectDestination as RedirectDestination
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Uses as Uses

type Grammar = Reference.Grammar

type Effect = Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)

-- | What damage is dealt to, as an instruction puts it.
data Recipient
  = -- | What the instruction names, settled as it resolves.
    To ObjectRef.ObjectRef
  | -- | Whatever fits as the damage would be dealt (CR 611.2c).
    ToAny Damage.Covered
  deriving (Eq, Ord, Show)

-- | What deals it, likewise.
data Dealer
  = By ObjectRef.ObjectRef
  | ByAny Noun.Conjunct
  | -- | One the player chooses (CR 609.7a).
    ByChosen Noun.Conjunct
  deriving (Eq, Ord, Show)

recipient :: Grammar Recipient
recipient =
  let settled = Grammar.choice [Reference.inSlot (Grammar.choice [Reference.targetDamaged, Reference.targetPlayer, Reference.thatPlayer, permanents]), Grammar.exactly "you" (ObjectRef.InSlot Target.youSlot), Reference.hosting]
   in Grammar.choice
        [ Grammar.embed To (\r -> case r of To x -> Just x; _ -> Nothing) settled,
          Grammar.embed ToAny (\r -> case r of ToAny c -> Just c; _ -> Nothing) (Grammar.admitting (const (/= (Just PlayerRelation.You, Nothing))) (Damage.covered Oracle.Filter.Plural))
        ]

-- | Permanents already named, or targeted here.
permanents :: Grammar SlotName.SlotName
permanents = Grammar.choice [Reference.source, Reference.pronoun "it", Reference.that, Reference.pronouns "them", Reference.pronouns "those creatures", Reference.targetPermanent Oracle.Filter.Singular, Reference.targetPermanent Oracle.Filter.Plural]

named, described, picked :: Grammar Dealer
named = Grammar.embed By (\d -> case d of By r -> Just r; _ -> Nothing) (Reference.inSlot (Grammar.choice [permanents, Reference.targetSpell]))
described = Grammar.embed ByAny (\d -> case d of ByAny f -> Just f; _ -> Nothing) (Damage.dealers Oracle.Filter.Plural)
picked = Grammar.embed ByChosen (\d -> case d of ByChosen f -> Just f; _ -> Nothing) Damage.chosen

dealer :: Grammar Dealer
dealer = Grammar.choice [picked, named, described]

-- | Whom the damage is headed for and what would deal it, in the passive, with
-- "this turn" wherever it stands: " to it this turn", " this turn by creatures
-- with flying".
passive :: Grammar (Maybe Recipient, Maybe Dealer)
passive =
  let to = Grammar.before " to " recipient
      by = Grammar.before " by " dealer
      turn = " this turn"
      toOnly = Grammar.partial (\r -> Just (Just r, Nothing)) (\(r, d) -> maybe r (const Nothing) d)
      byOnly = Grammar.partial (\d -> Just (Nothing, Just d)) (\(r, d) -> maybe d (const Nothing) r)
      each = Grammar.partial (\(r, d) -> Just (Just r, Just d)) (\(r, d) -> (,) <$> r <*> d)
   in Grammar.choice
        [ Grammar.exactly turn (Nothing, Nothing),
          toOnly (Grammar.after to turn),
          byOnly (Grammar.after by turn),
          Grammar.before turn (toOnly to),
          Grammar.before turn (byOnly by),
          each (Grammar.both (Grammar.after to turn) by),
          each (Grammar.before turn (Grammar.both to by)),
          each (Grammar.after (Grammar.both to by) turn)
        ]

-- | The same in the active: "a source of your choice would deal to you this
-- turn", given what stands before "would".
active :: Grammar a -> Grammar (Dealer, (Maybe Recipient, a))
active damage = Grammar.both (Grammar.after dealer " would deal") (Grammar.partial (\(a, r) -> Just (r, a)) (\(r, a) -> Just (a, r)) (Grammar.after (Grammar.both damage (Damage.maybe_ (Grammar.before " to " recipient))) " this turn"))

-- | "Prevent all combat damage that would be dealt this turn" (CR 615.1).
shielding :: Grammar [Effect]
shielding =
  let passively = Grammar.both (Grammar.after Damage.kinded " that would be dealt") passive
      actively =
        Grammar.partial
          (\(k, (d, (r, ()))) -> Just (k, (r, Just d)))
          (\(k, (r, d)) -> fmap (\x -> (k, (x, (r, ())))) d)
          (Grammar.choice [Grammar.both (Grammar.after Damage.kinded " ") (active (Grammar.word "")), Grammar.both (Grammar.after Damage.kinded " that ") (active (Grammar.word ""))])
      -- "To and dealt by that creature".
      mutual =
        Grammar.partial
          (Just . both_)
          (\es -> case es of [Effect.PreventAllDamage p, _] | Just r <- PreventAllDamage.ref p, whole <- (PreventAllDamage.kind p, (r, PreventAllDamage.duration p)), es == both_ whole -> Just whole; _ -> Nothing)
          (Grammar.both (Grammar.after Damage.kinded " that would be dealt to and dealt by ") (Grammar.both (Reference.inSlot permanents) (Grammar.choice [Grammar.exactly " this turn" Duration.UntilEndOfTurn, Grammar.exactly " until your next turn" (Duration.UntilNextTurnOf Reference.you)])))
      both_ (k, (r, t)) = fmap (lasting t) [shield k (Just (To r)) Nothing, shield k Nothing (Just (By r))]
      -- "Dealt this combat by it and each creature it's blocking".
      allied =
        Grammar.partial
          (\(k, (t, rs)) -> Just (together k t rs))
          (\es -> case es of [Effect.PreventAllDamage p, Effect.PreventAllDamage q] | Just a <- PreventAllDamage.ref p, Just b <- PreventAllDamage.ref q, es == together (PreventAllDamage.kind p) (PreventAllDamage.duration p) (a, b) -> Just (PreventAllDamage.kind p, (PreventAllDamage.duration p, (a, b))); _ -> Nothing)
          (Grammar.mentioning " and each " (Grammar.both (Grammar.after Damage.kinded " that would be dealt") (Grammar.both (Grammar.choice [Grammar.exactly " this turn" Duration.UntilEndOfTurn, Grammar.exactly " this combat" Duration.UntilEndOfCombat]) (Grammar.before " by " (Grammar.both (Grammar.after (Reference.inSlot permanents) " and ") (Reference.every "each " Oracle.Filter.Singular))))))
      together k t (a, b) = fmap (lasting t . installed k Nothing . Just . By) [a, b]
      lasting t e = case e of
        Effect.PreventAllDamage p -> Effect.PreventAllDamage p {PreventAllDamage.duration = t}
        _ -> e
      arm make =
        Grammar.partial
          (\(k, (r, d)) -> make k r d)
          (\es -> shielded es >>= \(k, r, d) -> Monad.guard (make k r d == Just es) *> Just (k, (r, d)))
          (Grammar.choice [passively, actively])
      one = Grammar.choice (arm (\k r d -> Just [shield k r d]) : fmap (Reference.laxly . arm) [opcode, floating, yours])
   in Grammar.before "prevent all " (Grammar.choice [one, mutual, allied])

-- | The shield over those ends. One naming neither is Fog's (CR 615.1), and one
-- describing only what deals the damage is likewise a pattern.
shield :: Maybe DamageKind.DamageKind -> Maybe Recipient -> Maybe Dealer -> Effect
shield kind r d = case (r, d) of
  (Nothing, Nothing) -> fog kind (Filter.And [])
  (Nothing, Just (ByAny f)) -> fog kind f
  _ -> installed kind r d

-- | The shield as the prevention opcode, always.
installed :: Maybe DamageKind.DamageKind -> Maybe Recipient -> Maybe Dealer -> Effect
installed kind r d =
  let (whom, (who, what)) = case r of
        Just (To x) -> (Just x, (Nothing, Nothing))
        Just (ToAny c) -> (Nothing, c)
        Nothing -> (Nothing, (Nothing, Nothing))
      plain =
        PreventAllDamage.MkPreventAllDamage
          { PreventAllDamage.duration = Duration.UntilEndOfTurn,
            PreventAllDamage.kind = kind,
            PreventAllDamage.ref = whom,
            PreventAllDamage.whatRecipient = what,
            PreventAllDamage.whoRecipient = who,
            PreventAllDamage.direction = DamageDirection.DealtTo,
            PreventAllDamage.chosenSource = Nothing,
            PreventAllDamage.whatSource = Filter.And [],
            PreventAllDamage.riders = Seq.empty,
            PreventAllDamage.riderObligation = RiderObligation.Mandatory
          }
   in Effect.PreventAllDamage $ case d of
        Nothing -> plain
        Just (By x) -> plain {PreventAllDamage.ref = Just x, PreventAllDamage.direction = DamageDirection.DealtBy, PreventAllDamage.whatRecipient = case r of Just (To (ObjectRef.InSlot slot)) | slot == Target.selfSlot -> Just Filter.IsSource; _ -> what}
        Just (ByChosen f) -> plain {PreventAllDamage.chosenSource = Just f}
        Just (ByAny f) -> case r of
          Nothing -> plain {PreventAllDamage.whatSource = f, PreventAllDamage.whatRecipient = Just (Filter.And []), PreventAllDamage.whoRecipient = Just PlayerRelation.AnyPlayer}
          _ -> plain {PreventAllDamage.whatSource = f}

-- | Other ways card data writes a shield: as the opcode what is a pattern above,
-- or the reverse, and "you" by relation.
opcode, floating, yours :: Maybe DamageKind.DamageKind -> Maybe Recipient -> Maybe Dealer -> Maybe [Effect]
opcode kind r d = case (r, d) of
  (Nothing, Just (ByAny _)) -> Just [installed kind r d]
  _ -> Nothing
floating kind r d = case (r, d) of
  (Nothing, Just (By (ObjectRef.InSlot slot))) -> Just [fog kind (if slot == Target.selfSlot then Filter.IsSource else Filter.IsBound slot)]
  _ -> Nothing
yours kind r d = case (r, d) of
  (_, Just (By _)) -> Nothing
  (Just (To (ObjectRef.InSlot slot)), _) | slot == Target.youSlot -> Just [installed kind (Just (ToAny (Just PlayerRelation.You, Nothing))) d]
  _ -> Nothing

-- | A pattern preventing all that kind of damage from what it describes.
fog :: Maybe DamageKind.DamageKind -> Noun.Conjunct -> Effect
fog kind f =
  Effect.Replace
    Replace.MkReplace
      { Replace.duration = Duration.UntilEndOfTurn,
        Replace.uses = Uses.Unlimited,
        Replace.origin = ReplacementOrigin.Other,
        Replace.condition = Nothing,
        Replace.effect = ReplacementEffect.DamageR DamageR.MkDamageR {DamageR.matching = matching kind f (Nothing, Nothing), DamageR.rewrite = DamageRewrite.PreventAll, DamageR.riders = Seq.empty, DamageR.optional = False, DamageR.eachSource = False}
      }

matching :: Maybe DamageKind.DamageKind -> Noun.Conjunct -> Damage.Covered -> DamagePattern.DamagePattern
matching kind f (who, what) =
  DamagePattern.MkDamagePattern
    { DamagePattern.whichKind = kind,
      DamagePattern.whatSource = f,
      DamagePattern.whatRecipient = what,
      DamagePattern.whoRecipient = Damage.related who,
      DamagePattern.whichRecipient = Nothing,
      DamagePattern.whichSource = Nothing,
      DamagePattern.boundRecipient = Nothing,
      DamagePattern.whatAmount = Nothing
    }

-- | The ends of a shield, whichever way it is written.
shielded :: [Effect] -> Maybe (Maybe DamageKind.DamageKind, Maybe Recipient, Maybe Dealer)
shielded es =
  Damage.alone es >>= \e -> case e of
    Effect.PreventAllDamage p ->
      let from = case (PreventAllDamage.direction p, PreventAllDamage.ref p, PreventAllDamage.chosenSource p, PreventAllDamage.whatSource p) of
            (DamageDirection.DealtBy, Just r, _, _) -> Just (By r)
            (_, _, Just f, _) -> Just (ByChosen f)
            (_, _, _, Filter.And []) -> Nothing
            (_, _, _, f) -> Just (ByAny f)
          to = case (PreventAllDamage.direction p, PreventAllDamage.ref p, (PreventAllDamage.whoRecipient p, PreventAllDamage.whatRecipient p)) of
            (DamageDirection.DealtTo, Just r, _) -> Just (To r)
            (_, _, (Nothing, Nothing)) -> Nothing
            (DamageDirection.DealtBy, _, (Nothing, Just Filter.IsSource)) -> Just (To (ObjectRef.InSlot Target.selfSlot))
            (_, _, (Just PlayerRelation.AnyPlayer, Just (Filter.And []))) -> Nothing
            (_, _, (Just PlayerRelation.You, Nothing)) -> Just (To (ObjectRef.InSlot Target.youSlot))
            (_, _, c) -> Just (ToAny c)
       in Just (PreventAllDamage.kind p, to, from)
    Effect.Replace r
      | ReplacementEffect.DamageR d <- Replace.effect r ->
          let from = case DamagePattern.whatSource (DamageR.matching d) of
                Filter.And [] -> Nothing
                Filter.IsSource -> Just (By (ObjectRef.InSlot Target.selfSlot))
                Filter.IsBound slot -> Just (By (ObjectRef.InSlot slot))
                f -> Just (ByAny f)
           in Just (DamagePattern.whichKind (DamageR.matching d), Nothing, from)
    _ -> Nothing

-- | "Prevent the next 1 damage that would be dealt to each creature and each
-- player this turn", a shield for each (CR 615.7).
countdown :: Grammar [Effect]
countdown =
  let counted = Grammar.both (Grammar.after Number.amount " ") Damage.kinded
      -- "By a source of your choice", or nothing.
      from = Damage.maybe_ (Grammar.before " by " Damage.chosen)
      whom =
        Grammar.choice
          [ Grammar.embed (fmap To) (traverse (\r -> case r of To x -> Just x; _ -> Nothing)) (Grammar.separated (Grammar.word " and ") (Grammar.choice [Reference.damaged, Reference.hosting])),
            Reference.laxly (Grammar.exactly "you" [ToAny (Just PlayerRelation.You, Nothing)]),
            Grammar.partial (Just . (: []) . ToAny) (\rs -> case rs of [ToAny c] -> Just c; _ -> Nothing) (Grammar.admitting (const (\(who, what) -> Maybe.isJust who && Maybe.isJust what)) (Damage.covered Oracle.Filter.Plural))
          ]
      make ((n, kind), (rs, f)) = fmap (\r -> Effect.PreventNextDamage (next n kind r f)) rs
      match es = do
        ps <- traverse (\e -> case e of Effect.PreventNextDamage p -> Just p; _ -> Nothing) es
        p <- Maybe.listToMaybe ps
        let ends q = maybe (ToAny (PreventNextDamage.whoRecipient q, PreventNextDamage.whatRecipient q)) To (PreventNextDamage.ref q)
        Just ((PreventNextDamage.quantity p, PreventNextDamage.kind p), (fmap ends ps, PreventNextDamage.chosenSource p))
      -- "This turn to any number of targets, divided as you choose".
      opening = Grammar.after counted " that would be dealt this turn to "
      dividing =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens opening,
            Grammar.parse = \s t -> do
              ((n, kind), s1, t1) <- Grammar.parse opening s t
              (slot, s2, t2) <- Grammar.parse (Grammar.after (Reference.targetDivided n) ", divided as you choose") s1 t1
              pure ([Effect.PreventNextDamage (next (Quantity.Share slot) kind (To (ObjectRef.InSlot slot)) Nothing)], s2, t2),
            Grammar.render = \s es -> case es of
              [e@(Effect.PreventNextDamage p)]
                | Just (To (ObjectRef.InSlot slot)) <- fmap To (PreventNextDamage.ref p),
                  e == Effect.PreventNextDamage (next (Quantity.Share slot) (PreventNextDamage.kind p) (To (ObjectRef.InSlot slot)) Nothing) -> do
                    total <- foldMap (foldMap pure . TargetSlot.divided) (Map.lookup slot (Scope.slots s))
                    (t1, s1) <- Grammar.render opening s (total, PreventNextDamage.kind p)
                    (t2, s2) <- Grammar.render (Grammar.after (Reference.targetDivided total) ", divided as you choose") s1 slot
                    pure (t1 <> t2, s2)
              _ -> []
          }
   in Grammar.before "prevent the next " (Grammar.choice [Grammar.embed make match (Grammar.both (Grammar.after counted " that would be dealt to ") (Grammar.both (Grammar.after whom " this turn") from)), dividing])

next :: Quantity.Quantity -> Maybe DamageKind.DamageKind -> Recipient -> Maybe Noun.Conjunct -> PreventNextDamage.PreventNextDamage Effect
next n kind r from =
  let (whom, (who, what)) = case r of
        To x -> (Just x, (Nothing, Nothing))
        ToAny c -> (Nothing, c)
   in PreventNextDamage.MkPreventNextDamage
        { PreventNextDamage.duration = Duration.UntilEndOfTurn,
          PreventNextDamage.kind = kind,
          PreventNextDamage.ref = whom,
          PreventNextDamage.whatRecipient = what,
          PreventNextDamage.whoRecipient = who,
          PreventNextDamage.chosenSource = from,
          PreventNextDamage.whatSource = Filter.And [],
          PreventNextDamage.quantity = n,
          PreventNextDamage.riders = Seq.empty
        }

-- | "The next time a source of your choice would deal damage to you this turn,
-- prevent that damage" (CR 615.8).
instance_ :: Grammar [Effect]
instance_ =
  let halves = [(Rounding.Up, "up"), (Rounding.Down, "down")]
      outcomes =
        Grammar.choice
          ( [ Grammar.exactly "prevent that damage" NextDamageOutcome.Prevented,
              Grammar.embed (NextDamageOutcome.PreventedAllBut . Integer.toNaturalSaturating) (\o -> case o of NextDamageOutcome.PreventedAllBut n -> Just (toInteger n); _ -> Nothing) (Grammar.before "prevent all but " (Grammar.after Grammar.digits " of that damage"))
            ]
              <> fmap (\(how, word) -> Grammar.exactly ("prevent half that damage, rounded " <> word) (NextDamageOutcome.PreventedHalf how)) halves
              <> fmap (\(n, word) -> Grammar.exactly ("it deals " <> word <> " that damage instead") (NextDamageOutcome.Multiplied n)) [(2, "double"), (3, "triple")]
          )
      make ((d, (r, kind)), outcome) = do
        (whom, (who, what)) <- case r of
          Just (To x) -> Just (Just x, (Nothing, Nothing))
          Just (ToAny c) -> Just (Nothing, c)
          Nothing -> Just (Nothing, (Nothing, Nothing))
        let plain =
              NextDamageInstance.MkNextDamageInstance
                { NextDamageInstance.duration = Duration.UntilEndOfTurn,
                  NextDamageInstance.kind = kind,
                  NextDamageInstance.ref = whom,
                  NextDamageInstance.whatRecipient = what,
                  NextDamageInstance.whoRecipient = who,
                  NextDamageInstance.direction = DamageDirection.DealtTo,
                  NextDamageInstance.chosenSource = Nothing,
                  NextDamageInstance.whatSource = Filter.And [],
                  NextDamageInstance.riders = Seq.empty,
                  NextDamageInstance.outcome = outcome
                }
        fmap Effect.NextDamageInstance $ case (d, whom) of
          (By x, Nothing) -> Just plain {NextDamageInstance.ref = Just x, NextDamageInstance.direction = DamageDirection.DealtBy}
          -- A shield over nobody in particular is over all (CR 615.1).
          (ByChosen f, _) -> Just (if Maybe.isNothing r then plain {NextDamageInstance.whatRecipient = Just (Filter.And []), NextDamageInstance.whoRecipient = Just PlayerRelation.AnyPlayer} else plain) {NextDamageInstance.chosenSource = Just f}
          (ByAny f, _) | Maybe.isJust r -> Just plain {NextDamageInstance.whatSource = f}
          _ -> Nothing
      match e = case e of
        Effect.NextDamageInstance i ->
          let described_ = (NextDamageInstance.whoRecipient i, NextDamageInstance.whatRecipient i)
              to = if Foldable.elem described_ [(Nothing, Nothing), (Just PlayerRelation.AnyPlayer, Just (Filter.And []))] then Nothing else Just (ToAny described_)
              ends = case (NextDamageInstance.direction i, NextDamageInstance.ref i, NextDamageInstance.chosenSource i) of
                (DamageDirection.DealtBy, Just x, _) -> (By x, to)
                (_, x, Just f) -> (ByChosen f, maybe to (Just . To) x)
                (_, x, Nothing) -> (ByAny (NextDamageInstance.whatSource i), maybe to (Just . To) x)
           in Just ((fst ends, (snd ends, NextDamageInstance.kind i)), NextDamageInstance.outcome i)
        _ -> Nothing
   in Grammar.only (Grammar.partial make (\e -> Monad.mfilter ((== Just e) . make) (match e)) (Grammar.before "the next time " (Grammar.both (Grammar.after (active (Grammar.before " " Damage.kinded)) ", ") outcomes)))

-- | "The next 1 damage that would be dealt to ~ this turn is dealt to target
-- creature you control instead" (CR 614.9).
redirecting :: Grammar [Effect]
redirecting =
  let amount = Grammar.choice [Damage.some (Grammar.before "the next " (Grammar.after Number.amount " ")), Grammar.exactly "all " Nothing]
      make uses ((n, kind), ((r, d), to)) = do
        (whom, (who, what)) <- case r of
          Just (To x) -> Just (Just x, (Nothing, Nothing))
          Just (ToAny c) -> Just (Nothing, c)
          -- All of it, whomever it is headed for.
          Nothing -> Just (Nothing, (Just PlayerRelation.AnyPlayer, Just (Filter.And [])))
        let plain =
              RedirectDamage.MkRedirectDamage
                { RedirectDamage.duration = Duration.UntilEndOfTurn,
                  RedirectDamage.kind = kind,
                  RedirectDamage.amount = n,
                  RedirectDamage.from = whom,
                  RedirectDamage.whatRecipient = what,
                  RedirectDamage.whoRecipient = who,
                  RedirectDamage.to = RedirectDestination.Fixed to,
                  RedirectDamage.chosenSource = Nothing,
                  RedirectDamage.uses = uses,
                  RedirectDamage.whatSource = Filter.And [],
                  RedirectDamage.direction = DamageDirection.DealtTo,
                  RedirectDamage.optional = False
                }
        fmap Effect.RedirectDamage $ case d of
          Nothing -> Just plain
          Just (ByChosen f) -> Just plain {RedirectDamage.chosenSource = Just f}
          Just (ByAny f) -> Just plain {RedirectDamage.whatSource = f}
          Just (By _) -> Nothing
      match e = case e of
        Effect.RedirectDamage x
          | RedirectDestination.Fixed to <- RedirectDamage.to x ->
              let from = case (RedirectDamage.chosenSource x, RedirectDamage.whatSource x) of
                    (Just f, _) -> Just (ByChosen f)
                    (_, Filter.And []) -> Nothing
                    (_, f) -> Just (ByAny f)
                  towards = case (RedirectDamage.from x, (RedirectDamage.whoRecipient x, RedirectDamage.whatRecipient x)) of
                    (Just r, _) -> Just (To r)
                    (_, (Just PlayerRelation.AnyPlayer, Just (Filter.And []))) -> Nothing
                    (_, c) -> Just (ToAny c)
               in Just ((RedirectDamage.amount x, RedirectDamage.kind x), ((towards, from), to))
        _ -> Nothing
      onto = Grammar.choice [Reference.inSlot (Grammar.choice [Reference.targetDamaged, Reference.targetPlayer, permanents]), Grammar.exactly "you" (ObjectRef.InSlot Target.youSlot)]
      said uses = Grammar.partial (make uses) (\e -> Monad.mfilter ((== Just e) . make uses) (match e))
      -- "The next time a source of your choice would deal damage to you this
      -- turn, that damage is dealt to ~ instead" (CR 614.3).
      once =
        Grammar.partial
          (\((d, (r, kind)), to) -> Just ((Nothing, kind), ((r, Just d), to)))
          (\((n, kind), ((r, d), to)) -> Monad.guard (Maybe.isNothing n) *> fmap (\x -> ((x, (r, kind)), to)) d)
          (Grammar.both (Grammar.before "the next time " (Grammar.after (active (Grammar.before " " Damage.kinded)) ", ")) diverted)
      struck =
        Grammar.partial
          (\((kind, r), to) -> Just ((Nothing, kind), ((Just r, Nothing), to)))
          (\((n, kind), ((r, d), to)) -> Monad.guard (Maybe.isNothing n && Maybe.isNothing d) *> fmap (\x -> ((kind, x), to)) r)
          (Grammar.both (Grammar.before "the next time " (Grammar.both (Grammar.after Damage.kinded " would be dealt to ") (Grammar.after recipient " this turn, "))) diverted)
      diverted = Grammar.before "that damage is dealt to " (Grammar.after onto " instead")
   in Grammar.only $
        Grammar.choice
          [ said Uses.Unlimited (Grammar.both (Grammar.both amount (Grammar.after Damage.kinded " that would be dealt")) (Grammar.both passive (Grammar.before " is dealt to " (Grammar.after onto " instead")))),
            said Uses.Once once,
            said Uses.Once struck
          ]

-- | A shield, or several, with what else happens as it prevents damage (CR
-- 615.5), given how that is said.
prevention :: Grammar (RiderObligation.RiderObligation, [Effect]) -> Grammar [Effect]
prevention rider =
  let plain = Grammar.choice [shielding, countdown, instance_]
      ride (es, (obligation, rs)) =
        Damage.alone es >>= \e -> case e of
          Effect.PreventNextDamage p | obligation == RiderObligation.Mandatory -> Just [Effect.PreventNextDamage p {PreventNextDamage.riders = Seq.fromList rs}]
          Effect.NextDamageInstance i | obligation == RiderObligation.Mandatory -> Just [Effect.NextDamageInstance i {NextDamageInstance.riders = Seq.fromList rs}]
          Effect.PreventAllDamage p -> Just [Effect.PreventAllDamage p {PreventAllDamage.riders = Seq.fromList rs, PreventAllDamage.riderObligation = obligation}]
          -- The opcode carries what is added, with the targets it was given.
          Effect.Replace _ -> do
            (kind, r, d) <- shielded es
            Monad.guard (Maybe.isJust d)
            ride ([installed kind r d], (obligation, rs))
          _ -> Nothing
      unride es =
        Damage.alone es >>= \e -> case e of
          Effect.PreventNextDamage p | not (Foldable.null (PreventNextDamage.riders p)) -> Just ([Effect.PreventNextDamage p {PreventNextDamage.riders = Seq.empty}], (RiderObligation.Mandatory, Foldable.toList (PreventNextDamage.riders p)))
          Effect.NextDamageInstance i | not (Foldable.null (NextDamageInstance.riders i)) -> Just ([Effect.NextDamageInstance i {NextDamageInstance.riders = Seq.empty}], (RiderObligation.Mandatory, Foldable.toList (NextDamageInstance.riders i)))
          Effect.PreventAllDamage p
            | not (Foldable.null (PreventAllDamage.riders p)) ->
                let bare = [Effect.PreventAllDamage p {PreventAllDamage.riders = Seq.empty, PreventAllDamage.riderObligation = RiderObligation.Mandatory}]
                 in Just (maybe bare (\(k, r, d) -> [shield k r d]) (shielded bare), (PreventAllDamage.riderObligation p, Foldable.toList (PreventAllDamage.riders p)))
          _ -> Nothing
   in Grammar.choice [plain, Grammar.partial ride unride (Grammar.both (Count.defining (const id) (const Nothing) plain) rider), redirecting]
