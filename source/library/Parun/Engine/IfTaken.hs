{-# LANGUAGE Safe #-}

-- CR 118.12: the clauses an "If you do" hangs off, read of the clauses that ran.
-- Below both Parun.Engine.Resolve, which records them as it resolves an ability,
-- and Parun.Engine.Foresight, which asks what an ability not resolving would do.
module Parun.Engine.IfTaken where

import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.IfTaken as IfTaken

-- CR 118.12: does this clause's printed "If you do" hold? A clause naming no
-- earlier one always happens; one that names an earlier clause of this mode
-- instance happens only if that clause's instructions ran -- Tweeze's "you may
-- discard a card. If you do, draw a card".
--
-- Off the fold's record of what ran, so the answer is the one the named clause's
-- own riders gave (Clause.ifTaken says why that rather than the board), and a
-- name the fold has not reached -- a later clause, or one that does not exist --
-- has not run. ANY of the names is enough, which is what Worms of the Earth's "if
-- a player does either" prints over the two halves of an either-or pair; the
-- negative, Browbeat's "if no one does", holds when NONE of them ran. Lich's
-- "if you can't" holds when one did not run: CR 118.12 makes that instruction a
-- cost, and CR 118.3 refuses to start a cost that cannot be paid in full
-- (`exercises`; Egon, God of Death's ruling of 2021-02-05). Asked BEFORE the
-- other three, so a skipped clause raises no prompt.
--
-- A pure function rather than a Game action: it reads nothing but the fold.
holds :: Set.Set ClauseIndex.ClauseIndex -> Clause.Clause card ability -> Bool
holds ran clause = case Clause.ifTaken clause of
  Nothing -> True
  Just (IfTaken.AnyTaken names) -> Foldable.any (\x -> Set.member x ran) names
  Just (IfTaken.NoneTaken names) -> not (Foldable.any (\x -> Set.member x ran) names)
  Just (IfTaken.Couldnt names) -> not (Foldable.all (\x -> Set.member x ran) names)

-- The clauses an IfTaken names, whichever way it reads them.
named :: IfTaken.IfTaken -> [ClauseIndex.ClauseIndex]
named ifTaken = case ifTaken of
  IfTaken.AnyTaken clauses -> Foldable.toList clauses
  IfTaken.NoneTaken clauses -> Foldable.toList clauses
  IfTaken.Couldnt clauses -> Foldable.toList clauses

-- CR 118.12: is this clause such a "[do something]"?
namedAsCost :: [(ClauseIndex.ClauseIndex, Clause.Clause card ability)] -> ClauseIndex.ClauseIndex -> Bool
namedAsCost indexed cIdx = Foldable.any (Foldable.elem cIdx . foldMap named . Clause.ifTaken . snd) indexed
