{-# LANGUAGE Safe #-}

-- Every slot NAME a Parun.Types.Quantity carries: the reads and the rename,
-- each over Parun.Engine.Children.quantityChildren. Structural only -- nothing
-- here touches a GameState.
--
-- Its own module to avoid a MODULE CYCLE: Parun.Engine.Modal, which renames,
-- sits below Parun.Engine.Game, and Parun.Engine.Quantity and
-- Parun.Engine.Count above it.
module Parun.Engine.QuantitySlot where

import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.BoundSlots as BoundSlots
import qualified Parun.Engine.Children as Children
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.AttackingPlayers as AttackingPlayers
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SlotName as SlotName

-- The binding slots a quantity READS, the read half of the dataflow lint whose
-- write half is Resolve.definedSlots.
--
-- Binding.variableX is reported like any other slot: Parun.CardSpec puts it on
-- the AVAILABLE side exactly when the cost prints an {X}.
--
-- A PlayerRef's slots name a TARGET slot rather than an amount, so `slots`
-- leaves them to nestedRefs below.
slots :: Quantity.Quantity -> Set.Set SlotName.SlotName
slots =
  Const.getConst
    . Children.quantityChildren
      (Children.descendingQuantities (Const.Const . slots))
        { Children.slot = \_arity -> Const.Const . Set.singleton
        }

-- The quantity with each read of a slot in `amounts` answered by its amount:
-- the number it holds, how many it names, or a number read off what it names.
-- Production.settledCount asks CR 106.7's question of a slot not yet bound.
assuming :: Map.Map SlotName.SlotName Natural.Natural -> Quantity.Quantity -> Quantity.Quantity
assuming amounts quantity =
  let answered = case quantity of
        Quantity.InSlot slot -> Map.lookup slot amounts
        Quantity.BoundCount slot -> Map.lookup slot amounts
        Quantity.AgainstSlot against -> Map.lookup (AgainstSlot.slot against) amounts
        Quantity.Count count | Scope.OverBound _ slot <- Count.Type.scope count -> Map.lookup slot amounts
        _ -> Nothing
   in case answered of
        Just n -> Quantity.Literal (toInteger n)
        Nothing -> Identity.runIdentity (Children.quantityChildren (Children.descendingQuantities (Identity.Identity . assuming amounts)) quantity)

-- Every slot NAME a quantity carries, rewritten: what `slots` and nestedRefs
-- read. CR 700.2d's per-occurrence rename (Parun.Engine.Modal.instanceScope)
-- needs it: a target slot's CR 202.3 computed bound may name a SIBLING slot of
-- the same mode, so a mode chosen twice would otherwise judge occurrence 1's
-- bound against occurrence 0's answer. The function it is given is a PARTIAL
-- rename (Modal.ownSlot), so a name the mode does not declare comes back
-- unchanged. The Count arm: Parun.AbilitySlotLintSpec's "the lint itself
-- catches a chained sibling count".
renameSlots :: (SlotName.SlotName -> SlotName.SlotName) -> Quantity.Quantity -> Quantity.Quantity
renameSlots rename =
  let go quantity =
        case Identity.runIdentity
          ( Children.quantityChildren
              (Children.descendingQuantities (Identity.Identity . go))
                { Children.slot = \_arity -> Identity.Identity . rename,
                  Children.player = Identity.Identity . renamePlayerRef rename,
                  Children.scope = Identity.Identity . renameScope rename . mapScope (renamePlayerRef rename)
                }
              quantity
          ) of
          Quantity.Count c -> Quantity.Count c {Count.Type.filter = BoundSlots.renameBound rename (Count.Type.filter c)}
          renamed -> renamed
   in go

-- Every read of a slot this quantity makes that `slots` above does not report:
-- a PlayerRef nested inside it, which names a TARGET slot rather than an amount
-- one, and CR 400.7j's Scope.OverBound, which names a slot outright. `Left` is
-- a reference, whose ARITY only the reader knows (Resolve.playerRefSlots);
-- `Right` is a slot named directly.
nestedRefs :: Quantity.Quantity -> Set.Set (Either PlayerRef.PlayerRef SlotName.SlotName)
nestedRefs =
  Const.getConst
    . Children.quantityChildren
      (Children.descendingQuantities (Const.Const . nestedRefs))
        { Children.player = Const.Const . Set.singleton . Left,
          Children.scope = Const.Const . scopeRefs
        }

-- Every Count reachable from a Quantity. ONE enumeration, so its readers cannot
-- disagree about where a Count sits.
nestedCounts :: Quantity.Quantity -> [Count.Type.Count Quantity.Quantity]
nestedCounts quantity =
  let own = case quantity of
        Quantity.Count c -> [c]
        _ -> []
   in own <> Const.getConst (Children.quantityChildren (Children.descendingQuantities (Const.Const . nestedCounts)) quantity)

-- A scope's own read. CR 608.2i's look-back names none of its own: a damage
-- look-back's recipients reach the player visitor through
-- Children.scopeChildren. The OverBound arm: Parun.AbilitySlotLintSpec's "the
-- lint itself catches a computed bound naming a slot through a player".
scopeRefs :: Scope.Scope keyword -> Set.Set (Either PlayerRef.PlayerRef SlotName.SlotName)
scopeRefs scope = case scope of
  Scope.InZone (InZone.MkInZone _ ref) -> Set.singleton (Left ref)
  Scope.InHistory _ -> Set.empty
  Scope.OverPlayers ref -> Set.singleton (Left ref)
  Scope.OverBound _ slot -> Set.singleton (Right slot)
  Scope.InPosition _ (InZone.MkInZone _ ref) -> Set.singleton (Left ref)
  Scope.AsTurnBegan (InZone.MkInZone _ ref) -> Set.singleton (Left ref)
  Scope.Anywhere -> Set.empty

-- Every slot NAME renameSlots above would rewrite, as a set: "which of this
-- announcement's own slots does this bound depend on".
allSlots :: Quantity.Quantity -> Set.Set SlotName.SlotName
allSlots quantity = Set.unions [slots quantity, refSlots quantity, countFilterSlots quantity]

-- What each nested Count's filter names (a Filter.HeldByBound). renameSlots'
-- Count arm is its rewriting partner.
countFilterSlots :: Quantity.Quantity -> Set.Set SlotName.SlotName
countFilterSlots = foldMap (BoundSlots.boundSlots . Count.Type.filter) . nestedCounts

-- The slots nestedRefs finds, each PlayerRef turned into the slots it names.
refSlots :: Quantity.Quantity -> Set.Set SlotName.SlotName
refSlots = foldMap (either playerRefSlots Set.singleton) . nestedRefs

-- renamePlayerRef's reading partner, derived from the same traversal so the two
-- cannot disagree about which arms name a slot.
-- Parun.Engine.Resolve.Slots.playerRefSlots adds the ARITY each read has.
playerRefSlots :: PlayerRef.PlayerRef -> Set.Set SlotName.SlotName
playerRefSlots = Const.getConst . overPlayerRefSlots (Const.Const . Set.singleton)

-- CR 700.2d's rename reaches a PlayerRef because a target slot's CR 202.3
-- computed bound may read one, and "that player" is then a sibling slot of the
-- same mode.
renamePlayerRef :: (SlotName.SlotName -> SlotName.SlotName) -> PlayerRef.PlayerRef -> PlayerRef.PlayerRef
renamePlayerRef rename = Identity.runIdentity . overPlayerRefSlots (Identity.Identity . rename)

-- Every slot NAME a reference carries, as one traversal. Exhaustive: a new
-- reference naming a slot must answer here rather than keep a printed name.
overPlayerRefSlots :: (Applicative f) => (SlotName.SlotName -> f SlotName.SlotName) -> PlayerRef.PlayerRef -> f PlayerRef.PlayerRef
overPlayerRefSlots f ref = case ref of
  PlayerRef.InSlot slot -> fmap PlayerRef.InSlot (f slot)
  PlayerRef.EachInSlot slot -> fmap PlayerRef.EachInSlot (f slot)
  PlayerRef.EachPlayerExcept slot -> fmap PlayerRef.EachPlayerExcept (f slot)
  PlayerRef.EachOpponentExcept slot -> fmap PlayerRef.EachOpponentExcept (f slot)
  PlayerRef.RelativeToBound relation slot -> fmap (PlayerRef.RelativeToBound relation) (f slot)
  PlayerRef.HolderOfBound holder hop slot -> fmap (PlayerRef.HolderOfBound holder hop) (f slot)
  PlayerRef.HoldersOfBound holder hop names -> fmap (PlayerRef.HoldersOfBound holder hop) (traverse f names)
  PlayerRef.OwnersOfExiledBy pile slot -> fmap (PlayerRef.OwnersOfExiledBy pile) (f slot)
  PlayerRef.PlayerHostOfBound slot -> fmap PlayerRef.PlayerHostOfBound (f slot)
  PlayerRef.AttackedByBound during slot -> fmap (PlayerRef.AttackedByBound during) (f slot)
  PlayerRef.DefendingPlayerOfBound slot -> fmap PlayerRef.DefendingPlayerOfBound (f slot)
  PlayerRef.Together refs -> fmap PlayerRef.Together (traverse (overPlayerRefSlots f) refs)
  PlayerRef.ChosenPlayerOfBound slot choice -> PlayerRef.ChosenPlayerOfBound <$> f slot <*> overPlayerChoiceSlots f choice
  -- The granting resolution's slots, which are the namespace of the effect
  -- holding the grant.
  PlayerRef.AtGrant inner -> fmap PlayerRef.AtGrant (overPlayerRefSlots f inner)
  PlayerRef.Attacking attacking -> fmap (\slot -> PlayerRef.Attacking attacking {AttackingPlayers.attacked = slot}) (f (AttackingPlayers.attacked attacking))
  PlayerRef.Neighbor neighbor anchor -> fmap (PlayerRef.Neighbor neighbor) (traverse f anchor)
  -- The ones that name no slot at all.
  PlayerRef.Relative _ -> pure ref
  PlayerRef.Specific _ -> pure ref
  PlayerRef.HolderOfObject _ _ -> pure ref
  PlayerRef.Candidate -> pure ref
  PlayerRef.Superlative _ -> pure ref
  PlayerRef.InRole _ -> pure ref
  PlayerRef.LostTheGame -> pure ref

-- | The slots a chosen player's choice names in the reader's namespace:
-- Targeted's is the named ability's instead.
overPlayerChoiceSlots :: (Applicative f) => (SlotName.SlotName -> f SlotName.SlotName) -> PlayerChoice.PlayerChoice -> f PlayerChoice.PlayerChoice
overPlayerChoiceSlots f choice = case choice of
  PlayerChoice.OtherChosenPlayers slot -> fmap PlayerChoice.OtherChosenPlayers (f slot)
  PlayerChoice.ChosenPlayer _ -> pure choice
  PlayerChoice.Promised _ _ -> pure choice
  PlayerChoice.SecretChooser -> pure choice
  PlayerChoice.Targeted _ _ -> pure choice

-- A scope's own slot, renamed: scopeRefs' Right arm turned around. The players
-- the other arms name are PlayerRefs, which renameSlots rewrites through
-- mapScope instead.
renameScope :: (SlotName.SlotName -> SlotName.SlotName) -> Scope.Scope keyword -> Scope.Scope keyword
renameScope rename scope = case scope of
  Scope.OverBound reading slot -> Scope.OverBound reading (rename slot)
  Scope.InZone _ -> scope
  Scope.OverPlayers _ -> scope
  Scope.InHistory _ -> scope
  Scope.InPosition {} -> scope
  Scope.AsTurnBegan {} -> scope
  Scope.Anywhere -> scope

-- A scope's reference, rewritten. Shared by bakeBound, forCandidate and
-- renameSlots, so a new scope carrying a reference fails to compile here rather
-- than keep an old one in any of them.
mapScope :: (PlayerRef.PlayerRef -> PlayerRef.PlayerRef) -> Scope.Scope keyword -> Scope.Scope keyword
mapScope f scope = case scope of
  Scope.InZone (InZone.MkInZone zone ref) -> Scope.InZone (InZone.MkInZone zone (f ref))
  Scope.OverPlayers ref -> Scope.OverPlayers (f ref)
  Scope.InHistory _ -> scope
  Scope.OverBound {} -> scope
  Scope.InPosition position (InZone.MkInZone zone ref) -> Scope.InPosition position (InZone.MkInZone zone (f ref))
  Scope.AsTurnBegan (InZone.MkInZone zone ref) -> Scope.AsTurnBegan (InZone.MkInZone zone (f ref))
  Scope.Anywhere -> scope
