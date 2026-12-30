{-# LANGUAGE Safe #-}

module Parun.Codec.CombatDamageAmount where

import qualified Parun.Codec.Measure as Measure
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount

codec :: Codec.Codec CombatDamageAmount.CombatDamageAmount
codec =
  Arm.keyed
    tagOf
    [ Arm.nullary "PowerAsPositive" CombatDamageAmount.PowerAsPositive,
      Arm.payload "EqualTo" Measure.codec CombatDamageAmount.EqualTo (\x -> case x of CombatDamageAmount.EqualTo y -> Just y; _ -> Nothing),
      Arm.nullary "NoCombatDamage" CombatDamageAmount.NoCombatDamage
    ]

tagOf :: CombatDamageAmount.CombatDamageAmount -> String
tagOf x = case x of
  CombatDamageAmount.PowerAsPositive -> "PowerAsPositive"
  CombatDamageAmount.EqualTo {} -> "EqualTo"
  CombatDamageAmount.NoCombatDamage -> "NoCombatDamage"
