{-# LANGUAGE Safe #-}

module Parun.Codec.Pool where

import qualified Parun.Codec.ZoneScope as ZoneScope
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.GraveyardPartner as GraveyardPartner
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.Pool as Pool

-- | Tagged rather than nullary-only, because CR 400.1's per-player graveyard
-- makes one arm carry a payload: the ZoneScope saying whose. The nullary arms
-- are unaffected, since Common.nullary IS Common.tagged with no value.
codec :: Codec.Codec Pool.Pool
codec =
  let partnerArm tag partner =
        Arm.payload tag ZoneScope.codec (Pool.CardsInGraveyardAnd partner) (\x -> case x of Pool.CardsInGraveyardAnd p y | p == partner -> Just y; _ -> Nothing)
   in Arm.tagged
        tagOf
        [ Arm.nullary "Creatures" Pool.Creatures,
          Arm.nullary "Players" Pool.Players,
          Arm.nullary "AnyTarget" Pool.AnyTarget,
          Arm.nullary "Permanents" Pool.Permanents,
          Arm.nullary "Spells" Pool.Spells,
          Arm.nullary "Abilities" Pool.Abilities,
          Arm.nullary "SpellsAndPermanents" Pool.SpellsAndPermanents,
          Arm.nullary "SpellsAndAbilities" Pool.SpellsAndAbilities,
          Arm.nullary "PlayersAndPlaneswalkers" Pool.PlayersAndPlaneswalkers,
          -- One nullary arm per PermanentPartner: neither half carries a payload.
          Arm.nullary "PermanentsAndPlayers" (Pool.PermanentsAnd PermanentPartner.Players),
          Arm.nullary "PermanentsAndExiledCards" (Pool.PermanentsAnd PermanentPartner.ExiledCards),
          Arm.nullary "PermanentsAndCommanders" (Pool.PermanentsAnd PermanentPartner.Commanders),
          Arm.nullary "PermanentsAndTrackers" (Pool.PermanentsAnd PermanentPartner.Trackers),
          Arm.payload "CardsInGraveyard" ZoneScope.codec Pool.CardsInGraveyard (\x -> case x of Pool.CardsInGraveyard y -> Just y; _ -> Nothing),
          -- Nullary: CR 400.1's shared zones have no per-player copy for a payload
          -- to select among.
          Arm.nullary "CardsInExile" Pool.CardsInExile,
          Arm.nullary "CardsInAnte" Pool.CardsInAnte,
          Arm.nullary "CardsInHand" Pool.CardsInHand,
          -- One arm per GraveyardPartner, told apart by the tag alone as
          -- Parun.Codec.ZoneScope's slot-named arms are: each carries only the
          -- graveyard half's ZoneScope.
          partnerArm "CreaturesAndCardsInGraveyard" GraveyardPartner.BattlefieldCreatures,
          partnerArm "CardsInGraveyardAndExile" GraveyardPartner.ExiledCards,
          partnerArm "SpellsPermanentsAndCardsInGraveyard" GraveyardPartner.SpellsAndPermanents
        ]

tagOf :: Pool.Pool -> String
tagOf x = case x of
  Pool.Creatures {} -> "Creatures"
  Pool.Players {} -> "Players"
  Pool.AnyTarget {} -> "AnyTarget"
  Pool.Permanents {} -> "Permanents"
  Pool.Spells {} -> "Spells"
  Pool.Abilities {} -> "Abilities"
  Pool.SpellsAndPermanents {} -> "SpellsAndPermanents"
  Pool.SpellsAndAbilities {} -> "SpellsAndAbilities"
  Pool.PlayersAndPlaneswalkers {} -> "PlayersAndPlaneswalkers"
  Pool.PermanentsAnd partner -> case partner of
    PermanentPartner.Players -> "PermanentsAndPlayers"
    PermanentPartner.ExiledCards -> "PermanentsAndExiledCards"
    PermanentPartner.Commanders -> "PermanentsAndCommanders"
    PermanentPartner.Trackers -> "PermanentsAndTrackers"
  Pool.CardsInGraveyard {} -> "CardsInGraveyard"
  Pool.CardsInExile {} -> "CardsInExile"
  Pool.CardsInAnte {} -> "CardsInAnte"
  Pool.CardsInHand {} -> "CardsInHand"
  Pool.CardsInGraveyardAnd partner _ -> case partner of
    GraveyardPartner.BattlefieldCreatures -> "CreaturesAndCardsInGraveyard"
    GraveyardPartner.ExiledCards -> "CardsInGraveyardAndExile"
    GraveyardPartner.SpellsAndPermanents -> "SpellsPermanentsAndCardsInGraveyard"
