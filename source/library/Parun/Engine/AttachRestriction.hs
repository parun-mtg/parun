{-# LANGUAGE Safe #-}

-- CR 303.4 / 301.5 / 101.2 / 613.11: the continuous effects a DESTINATION puts
-- on what may become attached to it. Outside the layer system.
--
-- A refused pairing must neither be ATTACHED
-- (Parun.Engine.Attach.attachmentFor, and Parun.Engine.Stack for CR 608.3c's
-- Aura spell, which goes through no attachmentFor) nor be left STANDING by a
-- restriction that began later (Parun.Engine.Sba: fallsOff buries an Aura, CR
-- 704.5m, and becomesUnattached detaches an Equipment, CR 704.5n).
--
-- TWO ENTRY POINTS, for CR 702.16n: an Aura that says "this effect doesn't
-- remove Auras" spares them from the two state-based actions and says nothing
-- about what may become attached, so `refuses` and `removesGiven` differ in
-- whether a row's `spares` is read and in nothing else.
--
-- TARGETING is deliberately not asked here: an Aura spell may still target a
-- permanent that refuses it, and is put into the graveyard as it resolves
-- (docs/decisions/whether-an-aura-spell-enters-attached-to-a-permanent-that-cant-be-enchanted.md).
-- Protection's targeting clause (CR 702.16b) is
-- Parun.Engine.Target.targetable's.
--
-- TWO SOURCES of rows: a face's own Face.attachRestrictions, and the rows rule
-- 702 MINTS for a permanent holding a keyword
-- (Parun.Engine.Keyword.mintedAttachRestrictionsOf; CR 702.16c, 702.16d). Rule
-- 702.16c's PLAYER half rides Parun.Engine.PlayerEffect.protectedFrom, a player
-- not being an ObjectId.
module Parun.Engine.AttachRestriction where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.WordSwap as WordSwap
import qualified Parun.Types.AttachRestriction as AttachRestriction
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.RuleAbilities as RuleAbilities

-- CR 303.4 and CR 301.5 with CR 101.2: does any effect in force right now say
-- `subject` can't become attached to `host`?
--
-- As Parun.Engine.ObjectRestriction.restricted, the CR 305.7 and CR 613.1f
-- ability losses are asked of the RESTRICTING permanent, the CR 612.1 word swap
-- is applied to the affected set AND the attachers filter, and the affected set
-- is read against the FULL projection (CR 613.11).
--
-- The filter's frame is the RESTRICTING permanent: its id is Filter.IsSource
-- (Consecrate Land's "other Auras") and its controller CR 109.5's "you". For a
-- MINTED row that is the HOST. The subject is matched through its own
-- projection.
refuses :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
refuses = barredBy id Map.empty

-- CR 704.5m and CR 704.5n's question rather than CR 701.3a's: does anything in
-- force right now REMOVE `subject` from `host`, once it is attached anyway? The
-- same rows as `refuses`, each narrowed by its `spares` (CR 702.16n;
-- `removal`).
--
-- Against a pre-computed projection: Parun.Engine.Sba asks this once per
-- attached permanent on every state-based pass and already holds the CR 704.3
-- pre-pass map. Threading one down to Parun.Engine.Attach.attachmentFor, which
-- passes Map.empty to `refuses`, was considered and declined; see #2396.
removesGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
removesGiven = barredBy removal

-- CR 702.16n: a row asked as CR 704.5m's or CR 704.5n's question rather than CR
-- 701.3a's -- its attachers less its `spares`, a Not conjoined in the row's own
-- frame. Rule 702.16n's last sentence needs nothing here: a second protection
-- instance from the same quality is a distinct keyword when its exception
-- differs, so its own unnarrowed row still removes what this one spares.
removal :: AttachRestriction.AttachRestriction -> AttachRestriction.AttachRestriction
removal row = case AttachRestriction.spares row of
  Nothing -> row
  Just spared -> row {AttachRestriction.attachers = Filter.Type.And [AttachRestriction.attachers row, Filter.Type.Not spared]}

-- The body both questions share, and the one `refuses`'s haddock above describes
-- gate for gate. `narrow` is the only difference: the same rows, printed and
-- minted, each asked as a refusal or as a removal.
barredBy :: (AttachRestriction.AttachRestriction -> AttachRestriction.AttachRestriction) -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
barredBy narrow pcs subject host gs =
  let anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.abilityRemoval gs
      -- Forced at most once, and only by a board on which some permanent
      -- actually declares a prohibition.
      subjectView = Projection.viewOfObject subject gs
      hostView = Projection.project host gs
      grants = Projection.controlGrants gs
      -- CR 613.1f: what a stored grant gave the permanent, whose gates
      -- Projection.grantedRuleAbilities has asked already, with no CR 612.1
      -- word swap (CR 612.3) -- CombatRestriction.gathered's reading.
      grantedRules = Projection.grantedRuleAbilities gs
      fromGrant source = Foldable.any (fromRestriction source []) (RuleAbilities.attachRestrictions (grantedRules source))
      fromPermanent source = case RuleAbilities.attachRestrictions (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> False
        restrictions ->
          Projection.liveAfterLayers anySetter source gs
            && not (removed source)
            && Foldable.any (fromRestriction source (Projection.readerTextChanges source gs)) restrictions
      fromRestriction source changes printed =
        let restriction = narrow printed
            affected = AttachRestriction.affected restriction
            attachers = AttachRestriction.attachers restriction
            you = Projection.controllerOf source gs
            -- CR 611.3a: an "as long as" is asked live, AttackCost.inForce's
            -- reading, with the restricting permanent as source and "you".
            inForce = case AttachRestriction.while restriction of
              Nothing -> True
              Just condition -> Condition.holds (Projection.fullView gs) (Projection.sourceContext gs you source) gs source condition
            named =
              Projection.affectsUnder
                grants
                source
                host
                (if Foldable.null changes then affected else Projection.rewriteAffected changes affected)
                hostView
                gs
            barred =
              Filter.matches
                -- CR 123.6: the carrier is the row's source, which for a row
                -- rule 702.16 minted is the protected host itself -- the same
                -- frame this function's haddock states for the minted case.
                (Projection.sourceContext gs you source)
                  { Filter.carrierStickers = Game.stickersOn source gs
                  }
                subjectView
                (if Foldable.null changes then attachers else WordSwap.rewrite changes attachers)
         in inForce && named && barred
      -- CR 702: the rows rule 702 gives the HOST for holding a keyword
      -- (mintedAttachRestrictionsOf; CR 702.16c, 702.16d). Only the HOST's: no
      -- keyword says anything about what may be attached to somebody ELSE.
      -- `narrow` asks its rows as either question.
      --
      -- Read off the PROJECTION rather than the printed face, so a granted or
      -- removed keyword is seen (CR 613.1f). That is also why these rows skip
      -- the gates the printed ones take: the projection has already applied CR
      -- 305.7's and CR 613.1f's losses, and CR 612.2 does not reach what a
      -- keyword MEANS, hence the empty change list below.
      fromKeywords =
        Foldable.any
          (fromRestriction host [])
          (Keyword.mintedAttachRestrictionsOf (Projection.keywordsGiven pcs host gs))
   in fromKeywords || Foldable.any (\source -> fromPermanent source || fromGrant source) (Set.toList (GameState.battlefield gs))
