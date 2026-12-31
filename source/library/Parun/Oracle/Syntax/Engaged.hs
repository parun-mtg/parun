{-# LANGUAGE Safe #-}

-- What a description says its creatures are doing in combat, and to what:
-- "blocking it", "blocked by ~", "attacking you" (CR 508.1b, CR 509.1g).
module Parun.Oracle.Syntax.Engaged where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.BlockRoads as BlockRoads
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer

type Conjunct = Filter.Filter Keyword.Keyword

-- | Whether a description says what its creatures fight.
isEngaged :: Conjunct -> Bool
isEngaged f = case f of
  Filter.IsBlockPartnerOf _ _ -> True
  Filter.IsBlocking (Just _) -> True
  Filter.IsAttackingPlayer _ -> True
  Filter.IsAttackingPlaneswalker _ -> True
  Filter.IsAttacking (Just AloneAmong.EveryAttacker) -> True
  Filter.Or fs -> not (Foldable.null fs) && Foldable.all isEngaged fs
  _ -> False

-- | What blocked its creatures earlier, where that is all it says.
fighting :: Conjunct -> Maybe Conjunct
fighting f = case f of
  Filter.DeclaredThisTurn _ (DeclaredRole.BlockedBy (Just (_, g))) -> Just g
  _ -> Nothing

-- | Whether it says whom its creatures are attacking, or what blocks them.
isAttacking :: Conjunct -> Bool
isAttacking f = case f of
  Filter.IsBlockPartnerOf _ BlockRole.Attacker -> True
  Filter.IsAttackingPlayer _ -> True
  Filter.IsAttackingPlaneswalker _ -> True
  Filter.Or fs -> not (Foldable.null fs) && Foldable.all isAttacking fs
  _ -> False

-- | " blocking it", " that's attacking you", " it blocked this turn": "it" is the
-- source or the object named last.
clause :: Oracle.Filter.Number -> Grammar.Grammar Scope.Scope Conjunct
clause number =
  let being = case number of
        Oracle.Filter.Singular -> " that's "
        Oracle.Filter.Plural -> " that are "
      were = case number of
        Oracle.Filter.Singular -> "was"
        Oracle.Filter.Plural -> "were"
      -- What was put onto the battlefield blocking never blocked (CR 509.4).
      before slot word = do
        (window, lately) <- [(AttackWindow.ThisTurn, " this turn"), (AttackWindow.ThisCombat, " this combat")]
        let itself = if slot == Target.selfSlot then Filter.IsSource else Filter.IsBound slot
            declared = Filter.DeclaredThisTurn window
            by = declared (DeclaredRole.BlockedBy (Just (BlockRoads.ExceptEntering, itself)))
        [ Grammar.exactly (" " <> word <> " blocked" <> lately) by,
          Grammar.exactly (" that " <> were <> " blocked by " <> word <> lately) by,
          Grammar.exactly (" that blocked or " <> were <> " blocked by " <> word <> lately) (Filter.Or [declared (DeclaredRole.Blocked (Just itself)), by])
          ]
      fought :: [(String, Conjunct)]
      fought = foldMap (named Target.selfSlot) ["~"] <> fmap (\host -> ("blocking " <> host, Filter.IsBlocking (Just Filter.IsHostOfSource))) ["enchanted creature", "equipped creature"]
      named slot word =
        [ ("blocking " <> word, blockers slot),
          ("blocked by " <> word, attackers slot),
          ("blocking or blocked by " <> word, Filter.Or [blockers slot, attackers slot])
        ]
      aimed =
        [ ("attacking you", player PlayerRelation.You),
          ("attacking you or a planeswalker you control", Filter.Or [player PlayerRelation.You, Filter.IsAttackingPlaneswalker PlayerRelation.You]),
          ("attacking enchanted player", Filter.IsAttackingPlayer (ControllerRelation.NamedBySource SourcePlayer.Enchanted)),
          ("attacking your opponents", player PlayerRelation.Opponent),
          ("attacking one of your opponents", player PlayerRelation.Opponent),
          ("attacking your opponents and/or planeswalkers they control", Filter.Or [player PlayerRelation.Opponent, Filter.IsAttackingPlaneswalker PlayerRelation.Opponent])
        ]
      player = Filter.IsAttackingPlayer . ControllerRelation.Related
      last_ s = if Scope.plural s then [] else fmap (known s) (take 1 (Scope.antecedent s))
      -- What left was fighting as it last existed (CR 603.10a).
      known s slot = if Foldable.elem slot [Target.becameSlot, Trigger.departedCard] then Maybe.fromMaybe slot (Scope.departed s) else slot
      others s = take 1 (filter (/= Target.selfSlot) (Scope.antecedent s <> Scope.befallen s))
      pressed s = fmap (\slot -> ("attacking that player", Filter.IsAttackingPlayer (ControllerRelation.InSlot slot))) (Foldable.toList (Scope.person s))
      said s =
        Grammar.choice $
          foldMap (\(w, f) -> [Grammar.exactly (" " <> w) f, Grammar.exactly (being <> w) f]) (fought <> aimed <> pressed s <> foldMap (\slot -> named slot "it") (last_ s) <> foldMap (\slot -> named slot "that creature") (others s))
            <> foldMap (\slot -> Grammar.exactly " it's blocking" (attackers slot) : before slot "it") (last_ s)
            <> foldMap (\slot -> before slot "that creature") (others s)
            <> [Grammar.exactly " ~ is blocking" (attackers Target.selfSlot), Grammar.exactly (being <> "attacking alone") (Filter.IsAttacking (Just AloneAmong.EveryAttacker))]
      holding = Grammar.expecting (Grammar.anyOf (fmap Grammar.verbatim ["attacking", "block"]))
   in holding Grammar.MkGrammar {Grammar.opens = Grammar.starting [" "], Grammar.parse = \s t -> Grammar.parse (said s) s t, Grammar.render = \s f -> Grammar.render (said s) s f}

-- | What blocks the object in a slot, and what it blocks.
blockers, attackers :: SlotName.SlotName -> Conjunct
blockers slot
  | slot == Target.selfSlot = Filter.IsBlockPartnerOf Anchor.Source BlockRole.Blocker
  | otherwise = Filter.IsBlocking (Just (Filter.IsBound slot))
attackers slot
  | slot == Target.selfSlot = Filter.IsBlockPartnerOf Anchor.Source BlockRole.Attacker
  | otherwise = Filter.IsBlockPartnerOf (Anchor.Bound Nothing slot) BlockRole.Attacker
