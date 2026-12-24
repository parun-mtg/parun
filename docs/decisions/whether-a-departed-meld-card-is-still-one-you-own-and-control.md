# Whether a departed meld card is still one you own and control

- **Question**: Gisela, the Broken Blade's trigger exiles and melds "if you both
  own and control Gisela and a creature named Bruna, the Fading Light". Gisela
  is killed with the trigger on the stack, and Bruna is still there. Is the
  condition true as the ability resolves, so that Bruna is exiled alone?
- **Rules**: CR 603.4, 109.4, 608.2h, 113.7a; CR of 2026-11-06. Fang, Fearless
  l'Cie's ruling of 2025-06-06 on Vanille, Cheerful l'Cie's trigger: "the
  ability will check again as it tries to resolve. If you don't control both
  Fang and Vanille at that time, the ability won't resolve, you won't have the
  opportunity to pay {3}{B}{G}, and none of the ability's other effects will
  happen."
- **Decision**: False. Both cards are asked of the battlefield as it is, so
  Bruna stays, and so it does if an opponent has taken Gisela. The ruling names
  only Vanille and Fang; the other six meld cards share its wording and read
  the same. Gisela, Graf Rats and Titania, Voice of Gaea print the same
  intervening "if". Hanweir Battlements, Urza, Lord Protector and Mishra,
  Claimed by Gix print the "if" inside the effect, which CR 603.4 doesn't
  reach, so there the analogy is to the wording alone; Mishra's "are attacking"
  is asked with it, and its drain still happens.
- **Rejected**: Gisela is a specific object, so CR 608.2h and 113.7a read who
  owns and controls it as it last existed, and Bruna is exiled alone. The
  ruling refuses that for Vanille, and nothing in the wording sets the others
  apart.
- **Site**: the seven cards' battlefield count of `IsSource`, allowed by
  `Parun.EffectLintSpec`'s `standingSourceReaders` and proved by the scenarios
  `cr-603-4-vanille-killed-in-response-to-its-meld-trigger-offers-no-payment-and-leaves-fang`,
  `cr-603-4-gisela-killed-in-response-to-its-meld-trigger-leaves-bruna`,
  `cr-109-4-hanweir-battlements-returned-in-response-leaves-hanweir-garrison`
  and
  `cr-109-4-mishra-killed-in-response-to-its-attack-trigger-leaves-phyrexian-dragon-engine`.
- **Issue**: #14849, #15511.
