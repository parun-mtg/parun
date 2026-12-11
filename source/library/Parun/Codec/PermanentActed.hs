{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.PermanentActed where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.PermanentAction as PermanentAction
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PermanentActed as PermanentActed

-- | A bare object keyed by the record's field names, the permanent written with
-- whichever codec its parameter takes and the revealed card with whichever
-- fields the caller gives (`pure ()` writes none), and the spent mana and the
-- payer likewise.
codec :: (Typeable.Typeable revealed, Typeable.Typeable spent, Typeable.Typeable payer, Typeable.Typeable permanent) => Fields.Fields (PermanentActed.PermanentActed revealed spent payer permanent) revealed -> Fields.Fields (PermanentActed.PermanentActed revealed spent payer permanent) spent -> Fields.Fields (PermanentActed.PermanentActed revealed spent payer permanent) payer -> Codec.Codec permanent -> Codec.Codec (PermanentActed.PermanentActed revealed spent payer permanent)
codec revealedFields spentFields payerFields permanent = Fields.object $ do
  action <- Fields.required "action" PermanentAction.codec PermanentActed.action
  actor <- Fields.required "permanent" permanent PermanentActed.permanent
  revealed <- revealedFields
  spent <- spentFields
  payer <- payerFields
  pure PermanentActed.MkPermanentActed {PermanentActed.action = action, PermanentActed.permanent = actor, PermanentActed.revealed = revealed, PermanentActed.spent = spent, PermanentActed.payer = payer}
