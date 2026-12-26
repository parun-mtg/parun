{-# LANGUAGE Safe #-}

-- What an instruction stops objects and players from doing, or lets them, for a
-- time (CR 611.2).
module Parun.Oracle.Syntax.Restricting where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Casting as Casting
import qualified Parun.Oracle.Syntax.Dealing as Dealing
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Prevention as Prevention
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Prohibition as Prohibition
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
  let -- Not the source, where creatures have been named since.
      slot = Grammar.admitting (\s _ -> Scope.trailing s && Foldable.null (Scope.gathered s)) (Grammar.choice [Reference.pronoun "", Reference.pronouns ""])
   in Grammar.choice [unblocked slot "can't be blocked", undefended slot "can attack this turn as though it didn't have defender", Dealing.dealing (Grammar.after slot "deals ")]

-- | "Target creature can't block this turn", "it doesn't untap during its
-- controller's untap step for as long as ~ remains tapped".
prohibited :: Grammar Effect
prohibited =
  let one = Reference.inSlot (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular])
      many = Reference.inSlot (Grammar.choice [Reference.targetPermanent Oracle.Filter.Plural, Reference.pronouns "they", Reference.pronouns "those creatures"])
      block = Grammar.before " can't block" (Grammar.choice [Grammar.exactly " this turn" Duration.UntilEndOfTurn, Grammar.admitting (const (/= Duration.UntilEndOfTurn)) Time.trailing])
      -- The next untap step alone is worded otherwise, so this lasts longer.
      untap words_ = Grammar.before words_ Time.lingering
      said what = Grammar.partial (\(r, d) -> Just (r, (what, d))) (\(r, (w, d)) -> Monad.guard (w == what) *> Just (r, d))
   in Grammar.embed
        (\(r, (what, d)) -> Effect.Prohibit Prohibit.MkProhibit {Prohibit.what = what, Prohibit.duration = d, Prohibit.affected = RestrictedCreatures.Named r})
        (\e -> case e of Effect.Prohibit p | RestrictedCreatures.Named r <- Prohibit.affected p -> Just (r, (Prohibit.what p, Prohibit.duration p)); _ -> Nothing)
        ( Grammar.choice
            [ said Prohibition.Block (Grammar.both (Grammar.choice [one, many]) block),
              -- CR 701.19c.
              said Prohibition.Regenerate (Grammar.both (Grammar.choice [one, many]) (Grammar.exactly " can't be regenerated this turn" Duration.UntilEndOfTurn)),
              said (Prohibition.Untap UntapScope.UntapStep) (Grammar.both one (untap " doesn't untap during its controller's untap step")),
              said (Prohibition.Untap UntapScope.UntapStep) (Grammar.both many (untap " don't untap during their controllers' untap steps"))
            ]
        )

-- | "Target creature can't be blocked this turn except by Walls" (CR 509.1b).
unblockable :: Grammar Effect
unblockable =
  let named = [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular, Reference.targetPermanent Oracle.Filter.Plural, Reference.pronouns "they"]
   in unblocked (Grammar.choice named) " can't be blocked"

-- | "~ assigns no combat damage this turn" (CR 510.1a).
harmless :: Grammar Effect
harmless =
  let make slot = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.AssignCombatDamage CombatDamageAmount.NoCombatDamage, ModifyTarget.ref = ObjectRef.InSlot slot, ModifyTarget.each = Nothing}
      match e = case e of
        Effect.ModifyTarget m | ObjectRef.InSlot slot <- ModifyTarget.ref m -> Just slot
        _ -> Nothing
   in Grammar.embed make match (Grammar.after (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.that]) " assigns no combat damage this turn")

-- | "~ can attack this turn as though it didn't have defender" (CR 702.3b).
undefending :: Grammar Effect
undefending = undefended (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.that, Reference.targetPermanent Oracle.Filter.Singular]) " can attack this turn as though it didn't have defender"

-- | That whoever the words before name can attack so, in the words given.
undefended :: Grammar SlotName.SlotName -> String -> Grammar Effect
undefended who literal =
  let of_ slot = if slot == Target.selfSlot then Filter.IsSource else Filter.IsBound slot
      make slot = Effect.WaiveRule WaiveRule.MkWaiveRule {WaiveRule.duration = Duration.UntilEndOfTurn, WaiveRule.affected = of_ slot, WaiveRule.waives = RuleWaiver.Defender, WaiveRule.while = Nothing}
      match e = case e of
        Effect.WaiveRule w -> case WaiveRule.affected w of
          Filter.IsSource -> Just Target.selfSlot
          Filter.IsBound slot -> Just slot
          _ -> Nothing
        _ -> Nothing
   in Grammar.embed make match (Grammar.after who literal)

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
unblocked who literal =
  let make (slot, f) = Effect.ForbidBeingBlocked ForbidBeingBlocked.MkForbidBeingBlocked {ForbidBeingBlocked.duration = Duration.UntilEndOfTurn, ForbidBeingBlocked.affected = Filter.IsBound slot, ForbidBeingBlocked.blockers = f, ForbidBeingBlocked.allowed = 0}
      match e = case e of
        Effect.ForbidBeingBlocked f | Filter.IsBound slot <- ForbidBeingBlocked.affected f, ForbidBeingBlocked.allowed f == 0 -> Just (slot, ForbidBeingBlocked.blockers f)
        _ -> Nothing
      excepting = Grammar.admitting (const (\f -> case f of Filter.Not _ -> True; _ -> False)) Static.blockers
   in Grammar.embed make match $
        Grammar.both who (Grammar.choice [Grammar.before literal (Grammar.after Static.blockers " this turn"), Grammar.before (literal <> " this turn") excepting])
