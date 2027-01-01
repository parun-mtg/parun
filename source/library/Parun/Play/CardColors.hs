{-# LANGUAGE Safe #-}

-- | Which colours a card is, which it can be cast with, and which it makes, as
-- someone building a deck reads them off the card.
module Parun.Play.CardColors where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Card as EngineCard
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Projection.View as View
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaAmong as ManaAmong
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.TypeLine as TypeLine

-- | A card's colours as a deck shows them: those of the mana symbols in
-- its faces' costs.
cardColors :: Card.Card -> Set.Set Color.Color
cardColors = foldMap (View.manaCostColors . Face.manaCost) . Card.faces

-- | Every face cast with these colours of mana and generic mana alone: either
-- half of a split card (CR 709.3), else the front face. None of a land's.
castableFaces :: Set.Set Color.Color -> Card.Card -> [Face.Face Card.Card]
castableFaces colors card =
  let paid = Foldable.all (payable colors) . ManaCost.unwrap
      castable face = not (EngineCard.isLand face) && maybe False paid (Face.manaCost face)
   in filter castable (Foldable.toList (EngineCard.combinedFaces card))

-- | Whether a cost's symbol can be paid with these colours of mana, generic
-- mana and life (CR 107.4). Neither {C} nor {S}, {L} or {Z} can: the basic
-- lands anyone may add make none of them.
payable :: Set.Set Color.Color -> ManaSymbol.ManaSymbol -> Bool
payable colors symbol =
  let made manaType = case manaType of
        ManaType.Colored color -> Set.member color colors
        ManaType.Colorless -> False
   in case symbol of
        ManaSymbol.Generic _ -> True
        ManaSymbol.OfType manaType -> made manaType
        ManaSymbol.Hybrid hybrid -> made (Hybrid.left hybrid) || made (Hybrid.right hybrid)
        ManaSymbol.MonocoloredHybrid _ -> True
        ManaSymbol.Phyrexian _ -> True
        ManaSymbol.HybridPhyrexian _ -> True
        ManaSymbol.FromSource _ -> False
        ManaSymbol.Variable -> True
        ManaSymbol.ConfinedX _ -> True
        ManaSymbol.Endless each -> payable colors each

-- | All five colours.
every :: Set.Set Color.Color
every = Set.fromList [minBound .. maxBound]

-- | The colours of mana a land makes: by its basic land types (CR 305.6) and
-- its activated abilities, but for mana only some things may be paid with.
-- None for a card that is no land in hand.
landColors :: Printing.Printing -> Set.Set Color.Color
landColors printing =
  let card = Printing.card printing
      ofTypes = Set.fromList . Maybe.mapMaybe ManaSymbolText.colorOfManaType
      made addition = case ManaAddition.production addition of
        ManaProduction.OfType manaType -> ofTypes [manaType]
        ManaProduction.OneOf among -> ofTypes (Set.toList (ManaAmong.types among))
        ManaProduction.AnyColor _ -> every
        -- As a rule any colour, chosen as the land enters.
        ManaProduction.Chosen -> every
        ManaProduction.Circled -> Printing.circled printing
        -- The rest depend on the board.
        _ -> Set.empty
      free addition = Maybe.isNothing (ManaAddition.restriction addition)
      additions = filter free . Maybe.mapMaybe ManaAbility.manaProduced . Foldable.toList . Modal.allEffects . ActivatedAbility.modal
      ofFace face =
        ofTypes (Maybe.mapMaybe Subtype.Engine.subtypeMana (Foldable.toList (TypeLine.subtypes (Face.typeLine face))))
          <> foldMap (foldMap made . additions) (Face.activatedAbilities face)
   in if EngineCard.isLand (EngineCard.combined card) then foldMap (ofFace . snd) (EngineCard.landFaces card) else Set.empty
