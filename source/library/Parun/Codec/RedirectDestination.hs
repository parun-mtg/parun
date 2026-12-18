{-# LANGUAGE Safe #-}

module Parun.Codec.RedirectDestination where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.DamageDirection as DamageDirection
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.RedirectDestination as RedirectDestination

-- | Tagged, the recipient's codec a parameter: card data writes an ObjectRef and
-- an installed row a Recipient.
codec ::
  (Typeable.Typeable recipient) =>
  Codec.Codec recipient ->
  Codec.Codec (RedirectDestination.RedirectDestination recipient)
codec recipientCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "Fixed" recipientCodec RedirectDestination.Fixed (\x -> case x of RedirectDestination.Fixed y -> Just y; _ -> Nothing),
      Arm.payload "ControllerOf" DamageDirection.codec RedirectDestination.ControllerOf (\x -> case x of RedirectDestination.ControllerOf y -> Just y; _ -> Nothing)
    ]

tagOf :: RedirectDestination.RedirectDestination recipient -> String
tagOf x = case x of
  RedirectDestination.Fixed {} -> "Fixed"
  RedirectDestination.ControllerOf {} -> "ControllerOf"
