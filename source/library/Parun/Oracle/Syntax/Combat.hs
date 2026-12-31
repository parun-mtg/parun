{-# LANGUAGE Safe #-}

-- What an instruction has creatures do in combat: attack, block or be blocked
-- "if able", leave it, or become blocked (CR 508.1d, CR 509.1c, CR 506.4).
module Parun.Oracle.Syntax.Combat where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Minting as Minting
import qualified Parun.Oracle.Syntax.Mood as Mood
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Restricting as Restricting
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Selecting as Selecting
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Syntax.Token as Token
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CombatDeclaration as CombatDeclaration
import qualified Parun.Types.Create as Create
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HandedChoice as HandedChoice
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.NextWindow as NextWindow
import qualified Parun.Types.NextWindowOf as NextWindowOf
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.RemoveFromCombat as RemoveFromCombat
import qualified Parun.Types.RequireAttack as RequireAttack
import qualified Parun.Types.RequireBlock as RequireBlock
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.ReselectAttack as ReselectAttack
import qualified Parun.Types.ReselectedAttack as ReselectedAttack
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Unblocking as Unblocking

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

type Restricted = Restricting.Restricted

-- | "Target creature attacks this turn if able", "it must be blocked this turn if
-- able", "all creatures able to block it this turn do so".
required :: Grammar [Effect]
required =
  let singly = Grammar.choice [Restricting.one, matching (Restricting.each "each ")]
      jointly = Grammar.choice [Restricting.many, matching (Restricting.described ""), Scope.rarely (matching (Restricting.described "all "))]
      matching :: Grammar (Filter.Filter Keyword.Keyword) -> Grammar Restricted
      matching = Grammar.embed RestrictedCreatures.Matching (\r -> case r of RestrictedCreatures.Matching f -> Just f; _ -> Nothing)
   in Grammar.choice
        [ requiring singly " attacks" " blocks",
          requiring jointly " attack" " block",
          Grammar.only (sought (Grammar.choice [singly, jointly]) " must be blocked"),
          Grammar.only lured,
          Grammar.only pursued,
          incited,
          Grammar.only marshalled
        ]

-- | The same of the object named last, left unsaid: "target creature gets +3/+3
-- until end of turn and must be blocked this turn if able".
elided :: Grammar [Effect]
elided =
  let who = Restricting.named (Reference.inSlot Restricting.unsaid)
      -- Those there are as it resolves (Chemister's Trick's ruling).
      group = Restricting.named Restricting.unsaidAll
      -- Those there are as blockers are declared (CR 611.2c).
      whatever = Grammar.partial (\r -> case r of ObjectRef.EachMatching f -> Just (RestrictedCreatures.Matching f); _ -> Nothing) (\r -> case r of RestrictedCreatures.Matching f -> Just (ObjectRef.EachMatching f); _ -> Nothing) Restricting.unsaidAll
   in Grammar.choice [requiring (Grammar.choice [who, group]) "attacks" "blocks", Grammar.only (sought (Grammar.choice [who, whatever]) "must be blocked")]

-- | "Have target creature block it this turn if able".
compelled :: Grammar [Effect]
compelled = requiring Restricting.one " attack" " block"

-- | What must attack or block, in those words for each.
requiring :: Grammar Restricted -> String -> String -> Grammar [Effect]
requiring who attacks blocks =
  let single e = case e of
        [x] -> Just x
        _ -> Nothing
      attack =
        Grammar.partial
          (\((r, d), t) -> Just (attacking r d t))
          (\e -> case e of Effect.RequireAttack a -> Just ((RequireAttack.attacker a, RequireAttack.defender a), RequireAttack.duration a); _ -> Nothing)
          (Grammar.after (Grammar.both (Grammar.both who (Grammar.before attacks (Grammar.choice [unstated, Grammar.embed Just id (Grammar.before " " attacked)]))) bounded) " if able")
      block =
        Grammar.partial
          (\((r, d), t) -> Just (blocking r d t RequirementArity.EachSubject))
          (\e -> case e of Effect.RequireBlock b | RequireBlock.arity b == RequirementArity.EachSubject -> Just ((RequireBlock.blocker b, RequireBlock.attacker b), RequireBlock.duration b); _ -> Nothing)
          (Grammar.after (Grammar.both (recalling who (Grammar.before blocks (Grammar.choice [unstated, Grammar.embed Just id (Grammar.before " " Restricting.one)]))) bounded) " if able")
      both_ =
        Grammar.partial
          (\(r, t) -> Just [attacking r Nothing t, blocking r Nothing t RequirementArity.EachSubject])
          (\es -> case es of [Effect.RequireAttack a, Effect.RequireBlock _] -> Just (RequireAttack.attacker a, RequireAttack.duration a); _ -> Nothing)
          (Grammar.after (Grammar.both (Grammar.after who (attacks <> " or" <> spaced blocks)) bounded) " if able")
      spaced w = if take 1 w == " " then w else ' ' : w
   in Grammar.choice [Grammar.partial (Just . pure) single (Grammar.choice [attack, block]), both_]

-- | Two phrases, "it" in the second being what it was before the first: "whenever
-- ~ attacks, target creature blocks it this turn if able".
recalling :: Grammar a -> Grammar b -> Grammar (a, b)
recalling first second =
  let back s after = after {Scope.antecedent = Scope.antecedent s, Scope.plural = Scope.plural s}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens first,
          Grammar.parse = \s t -> do
            (a, after, rest) <- Grammar.parse first s t
            fmap (\(b, end, final) -> ((a, b), end, final)) (Grammar.parse second (back s after) rest),
          Grammar.render = \s (a, b) -> do
            (w, after) <- Grammar.render first s a
            fmap (Bifunctor.first (w <>)) (Grammar.render second (back s after) b)
        }

unstated :: Grammar (Maybe a)
unstated = Grammar.partial (const (Just Nothing)) (maybe (Just ()) (const Nothing)) (Grammar.word "")

attacking :: Restricted -> Maybe RecipientRef.RecipientRef -> Duration.Duration -> Effect
attacking r d t = Effect.RequireAttack RequireAttack.MkRequireAttack {RequireAttack.duration = t, RequireAttack.attacker = r, RequireAttack.defender = d}

blocking :: Restricted -> Maybe Restricted -> Duration.Duration -> RequirementArity.RequirementArity -> Effect
blocking r a t n = Effect.RequireBlock RequireBlock.MkRequireBlock {RequireBlock.duration = t, RequireBlock.blocker = r, RequireBlock.attacker = a, RequireBlock.arity = n}

-- | What is to be attacked (CR 508.1b).
attacked :: Grammar RecipientRef.RecipientRef
attacked =
  let players = Grammar.embed RecipientRef.Players (\r -> case r of RecipientRef.Players p -> Just p; _ -> Nothing)
      person = Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing)
   in Grammar.choice
        [ players (Grammar.exactly "you" (PlayerRef.Relative PlayerRelation.You)),
          players (person (Grammar.choice [Reference.targetPlayer, Reference.thatPlayer])),
          Grammar.exactly Reference.self (RecipientRef.Permanents (ObjectRef.InSlot Target.selfSlot))
        ]

-- | In which combats: this turn's, this one, or those of a time said first.
bounded :: Grammar Duration.Duration
bounded = Grammar.choice [Grammar.exactly " this turn" Duration.UntilEndOfTurn, Grammar.exactly " this combat" Duration.UntilEndOfCombat]

creatures :: Restricted
creatures = RestrictedCreatures.Matching (Filter.HasCardType CardType.Creature)

-- | One requirement, which any one blocker obeys (CR 509.1c).
sought :: Grammar Restricted -> String -> Grammar Effect
sought who literal =
  Grammar.partial
    (\(r, t) -> Just (blocking creatures (Just r) t RequirementArity.AnySubject))
    (\e -> case e of Effect.RequireBlock b | RequireBlock.arity b == RequirementArity.AnySubject, RequireBlock.blocker b == creatures -> fmap (\r -> (r, RequireBlock.duration b)) (RequireBlock.attacker b); _ -> Nothing)
    (Grammar.after (Grammar.both (Grammar.after who literal) (Grammar.choice [bounded, Scope.rarely (Grammar.exactly " each combat this turn" Duration.UntilEndOfTurn)])) " if able")

-- | "All creatures able to block it this turn do so": a requirement on each.
lured :: Grammar Effect
lured =
  Grammar.partial
    (\((f, r), t) -> Just (blocking (RestrictedCreatures.Matching f) (Just r) t RequirementArity.EachSubject))
    (\e -> case e of Effect.RequireBlock b | RequireBlock.arity b == RequirementArity.EachSubject, RestrictedCreatures.Matching f <- RequireBlock.blocker b -> fmap (\r -> ((f, r), RequireBlock.duration b)) (RequireBlock.attacker b); _ -> Nothing)
    (Grammar.after (Grammar.both (Grammar.both (Restricting.described "all ") (Grammar.before " able to block " Restricting.one)) bounded) " do so")

-- | "Target creature attacks during its controller's next combat phase if able".
pursued :: Grammar Effect
pursued =
  let next slot = Duration.DuringNextOf NextWindowOf.MkNextWindowOf {NextWindowOf.window = NextWindow.CombatPhase, NextWindowOf.player = PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot}
      make slot = attacking (RestrictedCreatures.Named (ObjectRef.InSlot slot)) Nothing (next slot)
      match e = case e of
        Effect.RequireAttack a | RestrictedCreatures.Named (ObjectRef.InSlot slot) <- RequireAttack.attacker a, e == make slot -> Just slot
        _ -> Nothing
   in Grammar.embed make match (Grammar.after (Grammar.choice [Reference.that, Reference.targetPermanent Oracle.Filter.Singular]) " attacks during its controller's next combat phase if able")

-- | "Until your next turn, creatures your opponents control attack each combat if
-- able and attack a player other than you if able".
incited :: Grammar [Effect]
incited =
  let make (t, (f, away)) = attacking (RestrictedCreatures.Matching f) Nothing t : (Monad.guard away *> [attacking (RestrictedCreatures.Matching f) (Just others) t])
      others = RecipientRef.Players (PlayerRef.Relative PlayerRelation.AnotherPlayer)
      match es = case es of
        Effect.RequireAttack a : rest | RestrictedCreatures.Matching f <- RequireAttack.attacker a -> Monad.mfilter ((== es) . make) (Just (RequireAttack.duration a, (f, not (Foldable.null rest))))
        _ -> Nothing
      said who attack = Grammar.both who (Grammar.choice [Grammar.exactly (attack <> " each combat if able") False, Grammar.exactly (attack <> " each combat if able and" <> attack <> " a player other than you if able") True])
   in Grammar.embed make match (Grammar.both Time.leading (Grammar.choice [said (Restricting.described "") " attack", said (Restricting.each "each ") " attacks"]))

-- | "For each opponent, create a 2/2 black Zombie creature token that attacks that
-- player each combat if able" (CR 508.1d).
dispatched :: Grammar [Static.Modification] -> Grammar Effect
dispatched quotation =
  let holder = SlotName.MkSlotName (Text.pack "opponent")
      made = SlotName.MkSlotName (Text.pack "tokens")
      create (n, (tapped, c)) = (Minting.creating Reference.you EntryRiders.defaultValue {EntryRiders.tapped = tapped} n c) {Create.slot = Just made}
      sent = attacking (RestrictedCreatures.Named (ObjectRef.InSlot made)) (Just (RecipientRef.Players (PlayerRef.InSlot holder)))
      make (tokens, t) = Selecting.looping PlayerRelation.Opponent holder [Effect.Create (create tokens), sent t]
      match e = case e of
        Effect.ForEach f | [Effect.Create c, Effect.RequireAttack a] <- Foldable.toList (ForEach.body f) -> Just ((Create.quantity c, (EntryRiders.tapped (Create.riders c), Create.card c)), RequireAttack.duration a)
        _ -> Nothing
      one (n, _) = n == Quantity.Literal 1
      person = Grammar.choice [Grammar.word "that opponent", Grammar.word "that player"]
      lasting = Grammar.choice [Grammar.exactly " this turn" Duration.UntilEndOfTurn, Grammar.exactly " each combat" Duration.Indefinite]
      said is that = Grammar.both (Grammar.after (Grammar.admitting (const (is . one)) (Token.tokens quotation)) that) (Grammar.partial (Just . snd) (Just . (,) ()) (Grammar.both person (Grammar.after lasting " if able")))
      -- One or more for each opponent.
      named s = s {Scope.antecedent = [made], Scope.befallen = [], Scope.called = [Text.pack "token"], Scope.gathered = Nothing, Scope.plural = True, Scope.minted = True, Scope.filled = Set.insert made (Scope.filled s)}
   in Reference.noting (const named)
        . Grammar.mentioning " if able"
        . Grammar.embed make match
        $ Grammar.partial (Just . snd) (Just . (,) ()) (Grammar.both (Grammar.choice [Grammar.word "for each opponent, create ", Scope.rarely (Grammar.word "for each opponent, you create ")]) (Grammar.choice [said id " that attacks ", said not " that attack "]))

-- | "Each of those creatures attacks its owner each combat if able".
homing :: Grammar Effect
homing =
  let each = SlotName.MkSlotName (Text.pack "creature")
      home = RecipientRef.Players (PlayerRef.HolderOfBound Holder.Owner Hop.Itself each)
      make (slot, t) = Effect.ForEach ForEach.MkForEach {ForEach.ref = ObjectRef.InSlot slot, ForEach.members = LoopMembers.Every, ForEach.slot = each, ForEach.body = Seq.singleton (attacking (RestrictedCreatures.Named (ObjectRef.InSlot each)) (Just home) t), ForEach.individually = False, ForEach.payGate = Nothing, ForEach.outcomes = Map.empty, ForEach.order = LoopOrder.Apnap}
      match e = case e of
        Effect.ForEach f | ObjectRef.InSlot slot <- ForEach.ref f, [Effect.RequireAttack a] <- Foldable.toList (ForEach.body f) -> Just (slot, RequireAttack.duration a)
        _ -> Nothing
      several = Grammar.choice [Reference.pronouns "those creatures", Reference.pronouns "them"]
   in Grammar.embed make match (Grammar.both (Grammar.before "each of " (Grammar.after several " attacks its owner")) (Grammar.after (Grammar.choice [Grammar.exactly " this turn" Duration.UntilEndOfTurn, Grammar.exactly " each combat" Duration.Indefinite]) " if able"))

-- | "You choose which creatures block this turn and how those creatures block"
-- (CR 508.1a, CR 509.1a).
marshalled :: Grammar Effect
marshalled =
  let make (d, t) =
        Effect.AffectPlayers
          AffectPlayers.MkAffectPlayers
            { AffectPlayers.duration = t,
              AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer),
              AffectPlayers.effect = PlayerEffect.YouChoose Nothing (HandedChoice.Declaration d)
            }
      match e = case e of
        Effect.AffectPlayers a | PlayerEffect.YouChoose Nothing (HandedChoice.Declaration d) <- AffectPlayers.effect a -> Monad.mfilter ((== e) . make) (Just (d, AffectPlayers.duration a))
        _ -> Nothing
   in Grammar.embed make match
        . Grammar.before "you choose which creatures "
        $ Grammar.choice
          [ Grammar.both (Grammar.exactly "attack" CombatDeclaration.Attackers) bounded,
            Grammar.both (Grammar.exactly "block" CombatDeclaration.Blockers) (Grammar.after bounded " and how those creatures block")
          ]

-- | "Remove it from combat" (CR 506.4), and what it alone had blocked becomes
-- unblocked where the words say so (CR 509.1h).
removed :: Grammar Effect
removed =
  let alone = [" that had become blocked by only that creature this combat", " that hadn't become blocked by another creature this combat"]
      unblocking = Grammar.choice (Grammar.exactly "" Unblocking.StayBlocked : fmap (\only_ -> Grammar.exactly (". Creatures it was blocking" <> only_ <> " become unblocked") Unblocking.SoleBlockedUnblocked) alone)
   in Grammar.embed
        (Effect.RemoveFromCombat . uncurry RemoveFromCombat.MkRemoveFromCombat)
        (\e -> case e of Effect.RemoveFromCombat r -> Just (RemoveFromCombat.removed r, RemoveFromCombat.unblocking r); _ -> Nothing)
        (Grammar.both (Grammar.before "remove " (Grammar.after Reference.object " from combat")) unblocking)

-- | "It blocks an attacking creature of your choice", or after "you may have" "it
-- block" one (CR 509.1a).
diverted :: Mood.Mood -> Grammar Effect
diverted mood =
  let blocks = if mood == Mood.Had then " block" else " blocks"
      match e = case e of
        Effect.BlockAttacker (ObjectRef.InSlot slot) -> Just slot
        _ -> Nothing
   in Grammar.embed (Effect.BlockAttacker . ObjectRef.InSlot) match (Grammar.after (Grammar.choice [Reference.pronoun "it", Reference.that]) (blocks <> " an attacking creature of your choice"))

-- | "Target unblocked attacking creature becomes blocked" (CR 509.1h), or each of
-- several does.
obstructed :: Grammar Effect
obstructed =
  let attacker = SlotName.MkSlotName (Text.pack "attacker")
      each ref = Effect.ForEach ForEach.MkForEach {ForEach.ref = ref, ForEach.members = LoopMembers.Every, ForEach.slot = attacker, ForEach.body = Seq.singleton (Effect.BecomesBlocked attacker), ForEach.individually = False, ForEach.payGate = Nothing, ForEach.outcomes = Map.empty, ForEach.order = LoopOrder.Apnap}
      several = Grammar.choice [Reference.inSlot (Reference.targetPermanent Oracle.Filter.Plural), Reference.every "" Oracle.Filter.Plural]
   in Grammar.choice
        [ Grammar.embed Effect.BecomesBlocked (\e -> case e of Effect.BecomesBlocked slot -> Just slot; _ -> Nothing) (Grammar.after (Reference.targetPermanent Oracle.Filter.Singular) " becomes blocked"),
          Grammar.embed each (\e -> case e of Effect.ForEach f -> Just (ForEach.ref f); _ -> Nothing) (Grammar.after several " become blocked")
        ]

-- | "You may reselect which player or permanent target attacking creature is
-- attacking" (CR 508.7): the one it is attacking may be selected again.
reselected :: Grammar Effect
reselected =
  let make (kinds, slot) = Effect.ReselectAttack ReselectAttack.MkReselectAttack {ReselectAttack.creature = ObjectRef.InSlot slot, ReselectAttack.attacked = ReselectedAttack.Among kinds}
      match e = case e of
        Effect.ReselectAttack r | ObjectRef.InSlot slot <- ReselectAttack.creature r, ReselectedAttack.Among kinds <- ReselectAttack.attacked r -> Just (kinds, slot)
        _ -> Nothing
      whom = Grammar.choice [Grammar.exactly "player " (Set.singleton AttackTargetKind.OfPlayer), Grammar.exactly "player or permanent " (Set.fromList [minBound .. maxBound])]
      who = Grammar.choice [Reference.source, Reference.that, Reference.targetPermanent Oracle.Filter.Singular]
   in Grammar.embed make match (Grammar.before "you may reselect which " (Grammar.both whom (Grammar.after who " is attacking")))
