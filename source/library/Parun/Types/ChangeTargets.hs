{-# LANGUAGE Safe #-}

module Parun.Types.ChangeTargets where

import qualified Data.Maybe as Maybe
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChangeCount as ChangeCount
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.RecipientRef as RecipientRef

-- | CR 115.7a / 115.7b: change `count` of the targets of each spell or ability
-- on the stack `objects` names, freely or to a recipient `onto` names, by
-- choice or at random.
data ChangeTargets = MkChangeTargets
  { -- | The spells and abilities whose targets change.
    objects :: ObjectRef.ObjectRef,
    -- | Every target, apart or alike, or one (CR 115.7a / 115.7b).
    count :: ChangeCount.ChangeCount,
    -- | Nothing: each new target is any legal one, as `selection` picks it
    -- (Deflection). Just: each is a permanent or a player this names (Mizzium
    -- Meddler's "to this creature", Ricochet's "to the player with the lowest
    -- result").
    onto :: Maybe RecipientRef.RecipientRef,
    -- | What no new target may be, whatever `onto` admits: Chef's Kiss's "the
    -- new targets can't be you or a permanent you control".
    barred :: [RecipientRef.RecipientRef],
    -- | ByChoice: the resolving controller picks each new target among the
    -- others legal (CR 115.7a). AtRandom: each is drawn among every legal
    -- recipient not `barred`, the current one included (Grip of Chaos's
    -- "reselect its target at random", its rulings of 2004-10-04).
    selection :: CardSelection.CardSelection
  }
  deriving (Eq, Ord, Show)

-- | Every ref bounding the new targets, admitting or barring them.
newTargetRefs :: ChangeTargets -> [RecipientRef.RecipientRef]
newTargetRefs change = Maybe.maybeToList (onto change) <> barred change
