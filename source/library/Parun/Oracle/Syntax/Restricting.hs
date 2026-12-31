{-# LANGUAGE Safe #-}

-- What an instruction stops objects and players from doing, or lets them, for a
-- time (CR 611.2).
module Parun.Oracle.Syntax.Restricting where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Casting as Casting
import qualified Parun.Oracle.Syntax.Dealing as Dealing
import qualified Parun.Oracle.Syntax.Forbidding as Forbidding
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Prevention as Prevention
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackCostScope as AttackCostScope
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Types.CombatDamageObligation as CombatDamageObligation
import qualified Parun.Types.CombatDamageOption as CombatDamageOption
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DoesNotUntapNext as DoesNotUntapNext
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForbidAttack as ForbidAttack
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.NextWindow as NextWindow
import qualified Parun.Types.NextWindowOf as NextWindowOf
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.UntapScope as UntapScope
import qualified Parun.Types.WaiveRule as WaiveRule

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | "Damage can't be prevented this turn" (CR 615.12).
unprevented :: Grammar Effect
unprevented =
  Grammar.exactly
    "damage can't be prevented this turn"
    (Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = Duration.UntilEndOfTurn, AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer), AffectPlayers.effect = PlayerEffect.DamageCantBePrevented (Prevention.matching Nothing (Filter.And []) (Nothing, Nothing))})

-- | What more is said of the object named last, itself left unsaid: "~ gets +2/+0
-- until end of turn and can't be blocked this turn".
elided :: Grammar Effect
elided =
  Grammar.choice [unblocked unsaid "can't be blocked", unhindered (filtered unsaidAll) "can't be blocked", undefended unsaid "", Dealing.dealing (Grammar.after unsaid "deals ")]

-- | "Target creature can't block this turn", "it doesn't untap during its
-- controller's untap step for as long as ~ remains tapped", and the same of
-- whatever is so for that long: "creatures without flying can't block this turn"
-- (CR 611.2c).
prohibited :: Grammar Effect
prohibited =
  let block = Grammar.before " can't block" bounded
      -- The next untap step alone is worded otherwise, so this lasts longer.
      untap words_ = Grammar.before words_ Time.lingering
      said what = Grammar.partial (\(r, d) -> Just (r, (what, d))) (\(r, (w, d)) -> Monad.guard (w == what) *> Just (r, d))
   in Grammar.embed
        (\(r, (what, d)) -> Effect.Prohibit Prohibit.MkProhibit {Prohibit.what = what, Prohibit.duration = d, Prohibit.affected = r})
        (\e -> case e of Effect.Prohibit p -> Just (Prohibit.affected p, (Prohibit.what p, Prohibit.duration p)); _ -> Nothing)
        ( Grammar.choice
            [ said Prohibition.Block (Grammar.both (Grammar.choice [one, many, alike]) block),
              -- CR 701.19c.
              said Prohibition.Regenerate (Grammar.both (Grammar.choice [one, many]) (Grammar.exactly " can't be regenerated this turn" Duration.UntilEndOfTurn)),
              said (Prohibition.Untap UntapScope.UntapStep) (Grammar.both one (untap " doesn't untap during its controller's untap step")),
              said (Prohibition.Untap UntapScope.UntapStep) (Grammar.both many (untap " don't untap during their controllers' untap steps"))
            ]
        )

type Restricted = RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef

-- | The objects a restriction is on, by name, one and several.
one, many :: Grammar Restricted
one = named (Grammar.choice [Reference.inSlot (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular]), Reference.jointly, Reference.hosting])
many = named (Grammar.choice [Reference.inSlot (Grammar.choice [Reference.targetPermanent Oracle.Filter.Plural, Reference.pronouns "they", Reference.pronouns "those creatures"]), Reference.gathered ["they", "those creatures"]])

named :: Grammar ObjectRef.ObjectRef -> Grammar Restricted
named = Grammar.embed RestrictedCreatures.Named (\r -> case r of RestrictedCreatures.Named ref -> Just ref; _ -> Nothing)

-- | Whatever a description is of for as long as the restriction lasts (CR
-- 611.2c).
alike :: Grammar Restricted
alike = Grammar.embed RestrictedCreatures.Matching (\r -> case r of RestrictedCreatures.Matching f -> Just f; _ -> Nothing) (Grammar.choice [described "", Scope.rarely (each "each ")])

-- | The filter of permanents a description is of, in the plural and singular.
described, each :: String -> Grammar (Filter.Filter Keyword.Keyword)
described determiner = filtered (Reference.every determiner Oracle.Filter.Plural)
each determiner = filtered (Reference.every determiner Oracle.Filter.Singular)

filtered :: Grammar ObjectRef.ObjectRef -> Grammar (Filter.Filter Keyword.Keyword)
filtered = Grammar.partial (\r -> case r of ObjectRef.EachMatching f -> Just f; _ -> Nothing) (Just . ObjectRef.EachMatching)

-- | How long a restriction lasts, whose turn "this turn" is.
bounded :: Grammar Duration.Duration
bounded = Grammar.choice [Grammar.exactly " this turn" Duration.UntilEndOfTurn, Grammar.exactly " this combat" Duration.UntilEndOfCombat, Grammar.admitting (const (/= Duration.UntilEndOfTurn)) Time.trailing]

-- | "Target creature can't attack this turn" (CR 508.1c), or block either, and
-- "until your next turn, creatures can't attack you".
peaceful :: Grammar [Effect]
peaceful =
  let attack (r, d) = Effect.ForbidAttack ForbidAttack.MkForbidAttack {ForbidAttack.duration = d, ForbidAttack.affected = r, ForbidAttack.aimedAt = Nothing}
      sparing (d, (r, kinds)) = Effect.ForbidAttack ForbidAttack.MkForbidAttack {ForbidAttack.duration = d, ForbidAttack.affected = r, ForbidAttack.aimedAt = Just AimedAt.MkAimedAt {AimedAt.defenders = AimedPlayers.Scoped (PlayerScope.Related PlayerRelation.You), AimedAt.kinds = kinds, AimedAt.permanents = Nothing}}
      spared es = case es of
        [Effect.ForbidAttack f] -> fmap (\aimed -> (ForbidAttack.duration f, (ForbidAttack.affected f, AimedAt.kinds aimed))) (ForbidAttack.aimedAt f)
        _ -> Nothing
      block (r, d) = Effect.Prohibit Prohibit.MkProhibit {Prohibit.what = Prohibition.Block, Prohibit.duration = d, Prohibit.affected = r}
      match es = case es of
        Effect.ForbidAttack f : _ -> Just (ForbidAttack.affected f, ForbidAttack.duration f)
        _ -> Nothing
      who = Grammar.choice [one, many, alike]
   in Grammar.choice
        [ Grammar.embed (pure . attack) match (Grammar.both who (Grammar.before " can't attack" bounded)),
          Grammar.embed (\x -> [attack x, block x]) match (Grammar.both who (Grammar.before " can't attack or block" bounded)),
          Grammar.embed (pure . sparing) spared (Grammar.both Time.leading (Grammar.both who Static.besetting))
        ]

-- | "Until your next turn, target creature can't attack or block and its activated
-- abilities can't be activated", which is to detain it (CR 701.35a).
detained :: Grammar Effect
detained =
  let who = Reference.inSlot (Grammar.choice [Reference.pronoun "it", Reference.that, Reference.targetPermanent Oracle.Filter.Singular])
      said joint = Grammar.after who (" can't attack or block" <> joint <> "its activated abilities can't be activated")
   in Scope.rarely (Grammar.embed Effect.Detain (\e -> case e of Effect.Detain r -> Just r; _ -> Nothing) (Grammar.before "until your next turn, " (Grammar.choice (fmap said [" and ", ", and "]))))

-- | "Until your next turn, creatures can't attack you unless their controller pays
-- {2} for each of those creatures" (CR 508.1h), "this turn, creatures can't block
-- unless their controller pays {X} for each blocking creature they control" (CR
-- 509.1d).
taxed :: Grammar Effect
taxed =
  let ruling relation d e = Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = d, AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related relation), AffectPlayers.effect = e}
      attack scope who p = PlayerEffect.CostToAttack AttackCost.MkAttackCost {AttackCost.subject = who, AttackCost.perAttacker = p, AttackCost.scope = scope, AttackCost.while = Nothing}
      block who p = PlayerEffect.CostToBlock BlockCost.MkBlockCost {BlockCost.subject = who, BlockCost.perBlocker = p, BlockCost.attackers = Nothing, BlockCost.frame = PairwiseFrame.Counterpart, BlockCost.while = Nothing}
      creatures = Static.subject Oracle.Filter.Plural
      lasting = Grammar.choice [Time.leading, Grammar.exactly "this turn, " Duration.UntilEndOfTurn]
      yours :: Grammar Effect
      yours =
        Grammar.embed
          (\(d, ((who, kinds), p)) -> ruling PlayerRelation.You d (attack (AttackCostScope.Protecting kinds) who p))
          (\e -> case e of Effect.AffectPlayers a | PlayerEffect.CostToAttack c <- AffectPlayers.effect a, AttackCostScope.Protecting kinds <- AttackCost.scope c -> Just (AffectPlayers.duration a, ((AttackCost.subject c, kinds), AttackCost.perAttacker c)); _ -> Nothing)
          (Grammar.both lasting (Grammar.both (Grammar.both creatures Static.besetting) (Grammar.before " unless their controller pays " (Grammar.after Static.toll " for each of those creatures"))))
      -- The X announced for the ability.
      price = Grammar.choice [Static.toll, Grammar.admitting (\s _ -> Scope.known s == Scope.Announced) (Grammar.exactly "{X}" (PerCreature.Counted (Quantity.InSlot Target.xSlot)))]
      anyones :: Grammar Effect
      anyones =
        Grammar.embed
          (\(d, ((who, blocks), p)) -> ruling PlayerRelation.AnyPlayer d (if blocks then block who p else attack AttackCostScope.EveryAttack who p))
          ( \e -> case e of
              Effect.AffectPlayers a -> case AffectPlayers.effect a of
                PlayerEffect.CostToAttack c -> Just (AffectPlayers.duration a, ((AttackCost.subject c, False), AttackCost.perAttacker c))
                PlayerEffect.CostToBlock c -> Just (AffectPlayers.duration a, ((BlockCost.subject c, True), BlockCost.perBlocker c))
                _ -> Nothing
              _ -> Nothing
          )
          ( Grammar.both lasting . Grammar.partial (\(who, (blocks, p)) -> Just ((who, blocks), p)) (\((who, blocks), p) -> Just (who, (blocks, p))) . Grammar.both creatures $
              Grammar.choice (fmap (\(verb, blocks, noun) -> Grammar.partial (Just . (,) blocks) (\(b, p) -> Monad.guard (b == blocks) *> Just p) (Grammar.before (" can't " <> verb) (Grammar.before " unless their controller pays " (Grammar.after price (" for each " <> noun <> " creature they control"))))) [("attack", False, "attacking"), ("block", True, "blocking")])
          )
   in Grammar.mentioning " unless their controller pays " (Grammar.choice [yours, anyones])

-- | "It doesn't untap during its controller's next untap step" (CR 502.3).
dormant :: Grammar Effect
dormant =
  let match e = case e of
        Effect.DoesNotUntapNext d -> Just (DoesNotUntapNext.ref d, DoesNotUntapNext.steps d)
        _ -> Nothing
      single = Grammar.choice [Reference.inSlot (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular, Scope.rarely (Reference.pronouns "each of those creatures")]), Reference.jointly, Reference.hosting, Reference.every "each " Oracle.Filter.Singular]
      several = Grammar.choice [Reference.inSlot (Grammar.choice [Reference.pronouns "those creatures", Reference.pronouns "they", Reference.pronouns "those permanents", Reference.targetPermanent Oracle.Filter.Plural]), Reference.gathered ["those creatures", "they", "those permanents"]]
      steps opening final =
        Grammar.choice
          [ Grammar.exactly (opening <> " next untap " <> final) 1,
            Grammar.exactly (opening <> " next two untap steps") 2
          ]
   in Grammar.embed (Effect.DoesNotUntapNext . uncurry DoesNotUntapNext.MkDoesNotUntapNext) match $
        Grammar.choice
          [ Grammar.both single (Grammar.before " doesn't untap during " (steps "its controller's" "step")),
            Grammar.both several (Grammar.before " don't untap during " (Grammar.choice [steps "their controllers'" "steps", steps "their controller's" "step"]))
          ]

-- | "Lands you control don't untap during your next untap step": whatever is so
-- as that step comes (CR 611.2c).
asleep :: Grammar Effect
asleep =
  let make ((f, scope), player) = Effect.Prohibit Prohibit.MkProhibit {Prohibit.what = Prohibition.Untap scope, Prohibit.duration = Duration.DuringNextOf NextWindowOf.MkNextWindowOf {NextWindowOf.window = NextWindow.UntapStep, NextWindowOf.player = player}, Prohibit.affected = RestrictedCreatures.Matching f}
      match e = case e of
        Effect.Prohibit p
          | RestrictedCreatures.Matching f <- Prohibit.affected p,
            Prohibition.Untap scope <- Prohibit.what p,
            Duration.DuringNextOf w <- Prohibit.duration p ->
              Just ((f, scope), NextWindowOf.player w)
        _ -> Nothing
      scoped scope = Grammar.partial (\(f, who) -> Just ((f, scope), who)) (\((f, x), who) -> Monad.guard (x == scope) *> Just (f, who))
      itself :: Grammar (Filter.Filter Keyword.Keyword)
      itself = Grammar.partial (\slot -> Monad.guard (slot == Target.selfSlot) *> Just Filter.IsSource) (\f -> Monad.guard (f == Filter.IsSource) *> Just Target.selfSlot) (Grammar.choice [Grammar.after (Reference.again Reference.source (Reference.pronoun "it")) " ", unsaid])
      yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      your :: Grammar PlayerRef.PlayerRef
      your = Grammar.exactly "your" Reference.you
      holds f = Foldable.elem yours (Noun.conjuncts f)
      whose = Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing)
      -- Whose they are is whose step it is.
      agrees (f, who) = case who of
        PlayerRef.InSlot slot -> Foldable.elem (Filter.HeldByBound Holder.Controller slot) (Noun.conjuncts f)
        _ -> holds f
   in Grammar.embed make match . Grammar.choice $
        [ scoped UntapScope.UntapStep (Grammar.both itself (Grammar.before "doesn't untap during " (Grammar.after your " next untap step"))),
          scoped UntapScope.UntapStep . Grammar.admitting (const agrees) $
            Grammar.both (described "") (Grammar.before " don't untap during " (Grammar.after (Grammar.choice [your, whose (Reference.they "their"), whose (Reference.possessed Reference.thatPlayer)]) " next untap step")),
          -- Every untap of theirs in it, whoever controls them.
          scoped UntapScope.WholeUntapStep (Grammar.both (described "") (Grammar.before " don't untap during " (Grammar.after (whose (Reference.possessed Reference.targetPlayer)) " next untap step")))
        ]

-- | The object named last, left unsaid. Not the source, where creatures have
-- been named since.
unsaid :: Grammar SlotName.SlotName
unsaid = Grammar.admitting (\s _ -> Scope.trailing s && Foldable.null (Scope.gathered s)) (Grammar.choice [Reference.pronoun "", Reference.pronouns ""])

-- | The same of every permanent of a description: "each creature you control gets
-- +1/+0 until end of turn and can't be blocked this turn".
unsaidAll :: Grammar ObjectRef.ObjectRef
unsaidAll = Grammar.admitting (\s _ -> Scope.trailing s) (Reference.gathered [""])

-- | "Target player can't cast spells this turn", "until your next turn, players
-- can't gain life" (CR 611.2).
barred :: Grammar Effect
barred =
  let make (d, (who, e)) = Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = d, AffectPlayers.players = who, AffectPlayers.effect = e}
      match e = case e of
        Effect.AffectPlayers a -> Just (AffectPlayers.duration a, (AffectPlayers.players a, AffectPlayers.effect a))
        _ -> Nothing
      swapped = Grammar.partial (\(a, d) -> Just (d, a)) (\(d, a) -> Just (a, d))
      scoped :: Grammar PlayerRelation.PlayerRelation -> Grammar (AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef)
      scoped = Grammar.embed (AffectedPlayers.Scoped . PlayerScope.Related) (\p -> case p of AffectedPlayers.Scoped (PlayerScope.Related relation) -> Just relation; _ -> Nothing)
      person :: Grammar (AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef)
      person = Grammar.embed (AffectedPlayers.Named . PlayerRef.InSlot) (\p -> case p of AffectedPlayers.Named (PlayerRef.InSlot slot) -> Just slot; _ -> Nothing) (Grammar.choice [Reference.targetPlayer, Reference.thatPlayer, Reference.defender])
      related = Grammar.partial (\(relation, e) -> Just (AffectedPlayers.Scoped (PlayerScope.Related relation), e)) (\(p, e) -> case p of AffectedPlayers.Scoped (PlayerScope.Related relation) -> Just (relation, e); _ -> Nothing)
      said = Grammar.choice [Grammar.both (Grammar.after (Grammar.choice [scoped Forbidding.whoever, person]) " ") Forbidding.act, related (Forbidding.uncounterable "can't be countered")]
   in Grammar.embed make match (Grammar.choice [swapped (Grammar.both said (Grammar.choice [bounded, Grammar.exactly " for the rest of the game" Duration.Indefinite])), Grammar.both Time.leading said])

-- | "Target creature can't be blocked this turn except by Walls" (CR 509.1b).
unblockable :: Grammar Effect
unblockable =
  let whom = [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular, Reference.targetPermanent Oracle.Filter.Plural, Reference.pronouns "they"]
      host = Grammar.partial (\r -> Monad.guard (r == ObjectRef.EachMatching Filter.IsHostOfSource) *> Just Filter.IsHostOfSource) (\f -> Monad.guard (f == Filter.IsHostOfSource) *> Just (ObjectRef.EachMatching f)) Reference.hosting
   in Grammar.choice [unblocked (Grammar.choice whom) " can't be blocked", unhindered (described "") " can't be blocked", unhindered host " can't be blocked", evading]

-- | "Two target creatures you control that share a creature type can't be blocked
-- this turn", said of each (CR 601.2c).
unblockedPair :: Grammar [Effect]
unblockedPair =
  let barring slot = Effect.ForbidBeingBlocked ForbidBeingBlocked.MkForbidBeingBlocked {ForbidBeingBlocked.duration = Duration.UntilEndOfTurn, ForbidBeingBlocked.affected = Filter.IsBound slot, ForbidBeingBlocked.blockers = Filter.And [], ForbidBeingBlocked.allowed = 0}
      whom e = case e of
        Effect.ForbidBeingBlocked f | Filter.IsBound slot <- ForbidBeingBlocked.affected f -> Just slot
        _ -> Nothing
      match es = case traverse whom es of
        Just [a, b] -> Just (a, b)
        _ -> Nothing
   in Grammar.embed (\(a, b) -> [barring a, barring b]) match (Grammar.after Reference.kindredPair " can't be blocked this turn")

-- | "Target creature can't block ~ this turn" (CR 509.1b).
evading :: Grammar Effect
evading =
  let make f = Effect.ForbidBeingBlocked ForbidBeingBlocked.MkForbidBeingBlocked {ForbidBeingBlocked.duration = Duration.UntilEndOfTurn, ForbidBeingBlocked.affected = Filter.IsSource, ForbidBeingBlocked.blockers = f, ForbidBeingBlocked.allowed = 0}
      match e = case e of
        Effect.ForbidBeingBlocked f -> Just (ForbidBeingBlocked.blockers f)
        _ -> Nothing
      single :: Grammar (Filter.Filter Keyword.Keyword)
      single = Grammar.embed Filter.IsBound (\f -> case f of Filter.IsBound slot -> Just slot; _ -> Nothing) (Grammar.choice [Reference.that, Reference.targetPermanent Oracle.Filter.Singular])
   in Grammar.embed make match (Grammar.after (Grammar.choice [single, Static.combatants]) (" can't block " <> Reference.self <> " this turn"))

-- | "~ assigns no combat damage this turn" (CR 510.1a).
harmless :: Grammar Effect
harmless =
  let make slot = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.AssignCombatDamage CombatDamageAmount.NoCombatDamage, ModifyTarget.ref = ObjectRef.InSlot slot, ModifyTarget.each = Nothing}
      match e = case e of
        Effect.ModifyTarget m | ObjectRef.InSlot slot <- ModifyTarget.ref m -> Just slot
        _ -> Nothing
   in Grammar.embed make match (Grammar.after (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.that]) " assigns no combat damage this turn")

-- | "X target blocked creatures assign their combat damage this turn as though
-- they weren't blocked", or after "you may have" "~ assign its" (CR 510.1c), which
-- is settled by then.
unimpeded :: Bool -> Grammar Effect
unimpeded had =
  let make ref = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.AssignCombatDamageAs CombatDamageObligation.Mandatory CombatDamageOption.AsThoughUnblocked, ModifyTarget.ref = ref, ModifyTarget.each = Nothing}
      match e = case e of
        Effect.ModifyTarget m -> Just (ModifyTarget.ref m)
        _ -> Nothing
      said number (assign, whose, weren't) = Grammar.after (Reference.subject number) (" " <> assign <> " " <> whose <> " combat damage this turn as though " <> weren't <> " blocked")
   in Grammar.mentioning " combat damage this turn as though " $
        Grammar.embed make match (Grammar.choice [said Oracle.Filter.Singular (if had then "assign" else "assigns", "its", "it weren't"), said Oracle.Filter.Plural ("assign", "their", "they weren't")])

-- | "~ can attack this turn as though it didn't have defender" (CR 702.3b), "it
-- can block an additional creature this turn".
undefending :: Grammar Effect
undefending = undefended (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.that, Reference.targetPermanent Oracle.Filter.Singular]) " "

-- | That whoever the words before name can do so, after the space given.
undefended :: Grammar SlotName.SlotName -> String -> Grammar Effect
undefended who space =
  let of_ slot = if slot == Target.selfSlot then Filter.IsSource else Filter.IsBound slot
      make (slot, waiver) = Effect.WaiveRule WaiveRule.MkWaiveRule {WaiveRule.duration = Duration.UntilEndOfTurn, WaiveRule.affected = of_ slot, WaiveRule.waives = waiver, WaiveRule.while = Nothing}
      match e = case e of
        Effect.WaiveRule w -> case WaiveRule.affected w of
          Filter.IsSource -> Just (Target.selfSlot, WaiveRule.waives w)
          Filter.IsBound slot -> Just (slot, WaiveRule.waives w)
          _ -> Nothing
        _ -> Nothing
      waived =
        [ Grammar.exactly "can attack this turn as though it didn't have defender" RuleWaiver.Defender,
          -- CR 509.1a.
          Grammar.exactly "can block an additional creature this turn" (RuleWaiver.BlockLimit (Just 1)),
          Grammar.exactly "can block up to two additional creatures this turn" (RuleWaiver.BlockLimit (Just 2)),
          Grammar.exactly "can block any number of creatures this turn" (RuleWaiver.BlockLimit Nothing)
        ]
   in Grammar.embed make match (Grammar.both (Grammar.after who space) (Grammar.choice waived))

-- | "You may cast spells this turn as though they had flash" (CR 611.2a).
allowed :: Grammar [Effect]
allowed =
  let make e = Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = Duration.UntilEndOfTurn, AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You), AffectPlayers.effect = e}
      match e = case e of
        Effect.AffectPlayers a -> Just (AffectPlayers.effect a)
        _ -> Nothing
   in Grammar.embed (fmap make) (traverse match) Casting.allowed

-- | That whoever the words before name can't be blocked, in the words given.
unblocked :: Grammar SlotName.SlotName -> String -> Grammar Effect
unblocked who =
  unhindered (Grammar.embed Filter.IsBound (\f -> case f of Filter.IsBound slot -> Just slot; _ -> Nothing) who)

-- | That whatever the description before is of can't be blocked, likewise.
unhindered :: Grammar (Filter.Filter Keyword.Keyword) -> String -> Grammar Effect
unhindered who literal =
  let make (whom, (f, d)) = Effect.ForbidBeingBlocked ForbidBeingBlocked.MkForbidBeingBlocked {ForbidBeingBlocked.duration = d, ForbidBeingBlocked.affected = whom, ForbidBeingBlocked.blockers = f, ForbidBeingBlocked.allowed = 0}
      match e = case e of
        Effect.ForbidBeingBlocked f | ForbidBeingBlocked.allowed f == 0 -> Just (ForbidBeingBlocked.affected f, (ForbidBeingBlocked.blockers f, ForbidBeingBlocked.duration f))
        _ -> Nothing
      now = Grammar.choice [Grammar.exactly " this turn" Duration.UntilEndOfTurn, Grammar.exactly " this combat" Duration.UntilEndOfCombat]
      excepting = Grammar.admitting (const (\f -> case f of Filter.Not _ -> True; _ -> False)) Static.blockers
   in Grammar.embed make match $
        Grammar.both who (Grammar.before literal (Grammar.choice [Grammar.both Static.blockers now, Grammar.partial (\(d, f) -> Just (f, d)) (\(f, d) -> Just (d, f)) (Grammar.both now excepting)]))
