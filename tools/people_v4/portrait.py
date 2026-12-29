"""Signed adult feature weights on the CC0 hm08 topology, before fitting clothes."""
# bridge, depth, alar width, chin width/height/profile, cheekbone, lips,
# lower lid bag, upper fold. Last row is the courier.
CUTS = (
    (.27, .21, .16, .31,-.08, .15, .22, .13, .28,-.12),
    (-.25,-.14,-.23,-.26, .12,-.09, .32, .14, .05, .14),
    (.04, .12, .26, .12, .24, .13,-.16, .25,-.08,-.14),
    (.35, .29,-.12,-.14, .16,-.18, .26,-.11, .38, .12),
    (-.11, .08,-.18, .24, .11, .17, .09, .09, .07,-.16),
    (.16,-.12, .17,-.29,-.18, .03, .33,-.08, .15, .19),
    (-.28,-.19, .28, .35,-.17, .28, .15, .31,-.12, .11),
    (.36, .19,-.21,-.17, .32,-.12,-.12,-.16, .29,-.18),
    (.13,-.15, .19, .31,-.12, .24, .35, .17, .14, .08),
    (.24, .27, .12,-.13, .24,-.12, .21,-.08, .32,-.22),
    (-.32,-.18,-.08,-.24,-.13, .17, .16, .26,-.11, .18),
    (-.09, .25,-.14, .18, .12,-.18,-.15,-.23, .04,-.08),
    (.33, .18, .29, .38, .23, .16, .11, .29, .39,-.17),
    (-.15, .13,-.12,-.23, .27, .15, .35, .12, .16, .15),
    (.28,-.11, .08, .13,-.23,-.16, .29,-.09, .19,-.11),
    (.09, .31,-.18, .26, .27, .24,-.14, .08, .34, .08),
    (.12, .08,-.06, .13,-.05, .11, .17, .07, .08, .04),
)


def sculpt(human, index, morph):
    for feature, weight in zip(('nose-curve', 'nose-scale-depth', 'nose-nostrils-width',
                                'chin-width', 'chin-height', 'chin-prominent', 'cheek-bones',
                                'mouth-scale-horiz', 'eye-bag', 'eye-eyefold'), CUTS[index]):
        directions = {'nose-curve': ('concave', 'convex'), 'eye-eyefold': ('down', 'up')}
        suffix = directions.get(feature, ('decr', 'incr'))[weight > 0]
        for side in (('l-', 'r-') if feature.startswith(('eye-', 'cheek-')) else ('',)):
            human += morph(side + feature + '-' + suffix) * abs(weight)
