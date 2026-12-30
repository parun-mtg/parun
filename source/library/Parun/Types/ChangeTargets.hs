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
    -- | Each new target is one this names; Nothing is any legal one, as `selection` picks it.
    onto :: Maybe RecipientRef.RecipientRef,
    -- | What no new target may be, whatever `onto` admits.
    barred :: [RecipientRef.RecipientRef],
    -- | ByChoice: the resolving controller picks each among the others legal (CR 115.7a).
    --
    -- AtRandom: each is drawn among every legal recipient not `barred`, the
    -- current one included (Grip of Chaos's rulings of 2004-10-04).
    selection :: CardSelection.CardSelection
  }
  deriving (Eq, Ord, Show)

-- | Every ref bounding the new targets, admitting or barring them.
newTargetRefs :: ChangeTargets -> [RecipientRef.RecipientRef]
newTargetRefs change = Maybe.maybeToList (onto change) <> barred change
