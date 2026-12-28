# Colours that also work for colour-blind people

**Size:** small to medium. **Kind:** accessibility.

**What I saw.** The states are told apart mainly by red, orange, yellow and green, exactly the colours that about 8 % of men see poorly. The dark
backgrounds are also close together: the working state is `#473D2F`, the finished one `#473046`.

**Idea.** A preset chosen by measuring: simulate the common kinds of colour blindness, compute the perceived distance (CIEDE2000) between every
two states, and choose colours that keep a minimum distance in all of them. The icons in the title already help; there, shapes should differ too
(square, circle, triangle), not only colours.

**First step.** A script that prints the distances for each theme of today. Probably some are too small for everybody, not only for
colour-blind people.
