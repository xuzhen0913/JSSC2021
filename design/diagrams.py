# Block diagrams of the README as static pictures: python diagrams.py <output folder>
#   diagram_sar.png   the SAR core
#   diagram_ns.png    the noise-shaping loop around it
import sys
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, Circle

OUT = sys.argv[1] if len(sys.argv) > 1 else '.'
INK, SOFT, EDGE = '#1f2933', '#52606d', '#7b8794'
FILL = dict(blue='#e3effb', green='#e6f4ea', sand='#fbf1dc', grey='#f1f3f5')


def box(ax, x, y, w, h, text, fill='blue', size=10):
    ax.add_patch(FancyBboxPatch((x - w / 2, y - h / 2), w, h, boxstyle='round,pad=0,rounding_size=0.12',
                                fc=FILL[fill], ec=EDGE, lw=1.1, zorder=2))
    ax.text(x, y, text, ha='center', va='center', fontsize=size, color=INK, zorder=3, linespacing=1.25)


def arrow(ax, pts, head=True):
    """polyline through pts with an arrow head on the last segment"""
    for a, b in zip(pts[:-2], pts[1:-1]):
        ax.plot([a[0], b[0]], [a[1], b[1]], color=SOFT, lw=1.3, zorder=1, solid_capstyle='round')
    ax.annotate('', xy=pts[-1], xytext=pts[-2], zorder=1,
                arrowprops=dict(arrowstyle='-|>' if head else '-', color=SOFT, lw=1.3, shrinkA=0, shrinkB=0, mutation_scale=13))


def label(ax, x, y, text, ha='center', va='center', size=8.5):
    ax.text(x, y, text, ha=ha, va=va, fontsize=size, color=SOFT, zorder=3, linespacing=1.2)


def canvas(w, h, xlim, ylim):
    fig, ax = plt.subplots(figsize=(w, h))
    ax.set_xlim(*xlim), ax.set_ylim(*ylim), ax.set_aspect('equal'), ax.axis('off')
    fig.subplots_adjust(0, 0, 1, 1)
    return fig, ax


def sar():
    fig, ax = canvas(12.6, 3.9, (-0.2, 18.7), (-1.75, 4.05))
    H, y = 1.25, 2.8
    ax.text(0.75, y, 'Differential\ninput', ha='center', va='center', fontsize=10, color=INK)
    box(ax, 3.2, y, 2.5, H, 'Input switches\none per capacitor group', 'grey', 9.5)
    box(ax, 6.5, y, 2.7, H, 'Bridge CDAC \u00d7 2\nalso the sampling\ncapacitor, 400 fF', 'blue', 9.5)
    box(ax, 9.8, y, 2.6, H, 'StrongARM comparator\n6-bit offset trim per side', 'green', 9.5)
    box(ax, 13.1, y, 2.5, H, 'SAR logic\n11 dual-rail bit latches', 'sand', 9.5)
    box(ax, 16.3, y, 2.4, H, 'Digital weight\ncalibration', 'grey', 9.5)
    ax.text(18.3, y + 0.95, 'Output\ncode', ha='center', va='center', fontsize=10, color=INK)
    arrow(ax, [(1.5, y), (1.95, y)])
    arrow(ax, [(4.45, y), (5.15, y)])
    arrow(ax, [(7.85, y), (8.5, y)])
    arrow(ax, [(11.1, y), (11.85, y)])
    arrow(ax, [(14.35, y), (15.1, y)])
    arrow(ax, [(17.5, y), (18.3, y), (18.3, y + 0.55)])
    yb = 0.35
    box(ax, 6.5, yb, 2.7, 1.05, 'Reference selectors\nVDD, VCM, VSS', 'grey', 9.5)
    box(ax, 11.45, yb, 2.7, 1.05, 'Sequencer\none token per decision', 'sand', 9.5)
    arrow(ax, [(6.5, yb + 0.525), (6.5, y - H / 2)])
    arrow(ax, [(9.8, y - H / 2), (9.8, yb), (10.1, yb)])
    arrow(ax, [(12.8, yb), (13.1, yb), (13.1, y - H / 2)])
    arrow(ax, [(13.9, y - H / 2), (13.9, -1.1), (6.5, -1.1), (6.5, yb - 0.525)])
    label(ax, 10.2, -1.38, 'decisions select the reference of each capacitor group')
    fig.savefig(OUT + '/diagram_sar.png', dpi=170, facecolor='white')
    plt.close(fig)


def ns():
    fig, ax = canvas(12.6, 5.2, (-0.3, 18.6), (-2.1, 5.55))
    H, y, ym = 1.15, 3.3, 1.0
    ax.text(0.7, y, 'Differential\ninput', ha='center', va='center', fontsize=10, color=INK)
    box(ax, 3.0, y, 2.3, H, 'Bridge CDAC\nalso the sampling\ncapacitor', 'blue', 9.5)
    box(ax, 5.9, y, 2.0, H, 'CEF\nin series', 'grey', 9.5)
    ax.add_patch(Circle((8.9, y), 0.5, fc='white', ec=EDGE, lw=1.1, zorder=2))
    ax.text(8.9, y, 'VX1', ha='center', va='center', fontsize=9.5, color=INK, zorder=3)
    box(ax, 11.4, y, 2.0, H, 'CINT\nin series', 'grey', 9.5)
    box(ax, 14.1, y, 2.0, H, 'Comparator', 'green', 9.5)
    box(ax, 16.9, y, 2.0, H, 'SAR logic\n11 decisions', 'sand', 9.5)
    arrow(ax, [(1.4, y), (1.85, y)])
    arrow(ax, [(4.15, y), (4.9, y)], head=False)
    arrow(ax, [(6.9, y), (8.4, y)], head=False)
    arrow(ax, [(9.4, y), (10.4, y)], head=False)
    arrow(ax, [(12.4, y), (13.1, y)])
    arrow(ax, [(15.1, y), (15.9, y)])
    arrow(ax, [(16.9, y + H / 2), (16.9, 4.95), (3.0, 4.95), (3.0, y + H / 2)])
    label(ax, 9.95, 5.22, 'each decision switches one capacitor group')
    box(ax, 8.9, ym, 1.7, 1.0, 'FIDA', 'green', 10)
    box(ax, 3.9, ym, 1.6, 1.0, 'CSNC', 'sand', 9.5)
    box(ax, 6.15, ym, 2.2, 1.0, 'CFIR1\nCFIR2a / CFIR2b', 'sand', 9.5)
    box(ax, 11.4, ym, 1.6, 1.0, 'CIIR', 'sand', 9.5)
    arrow(ax, [(8.9, y - 0.5), (8.9, ym + 0.5)])
    arrow(ax, [(8.05, ym), (7.25, ym)])
    arrow(ax, [(9.75, ym), (10.6, ym)])
    arrow(ax, [(8.9, ym - 0.5), (8.9, -0.55), (3.9, -0.55), (3.9, ym - 0.5)])
    arrow(ax, [(3.9, ym + 0.5), (5.25, y - H / 2)])
    arrow(ax, [(6.15, ym + 0.5), (6.15, y - H / 2)])
    arrow(ax, [(11.4, ym + 0.5), (11.4, y - H / 2)])
    label(ax, 6.4, -0.85, 'first firing, at the end of sampling: amplified sampling error')
    label(ax, 12.45, ym, 'second firing, after the conversion,\nstores the amplified residue on CFIR and CIIR', ha='left')
    label(ax, 3.3, 2.1, 'put across CEF\nduring the conversion', ha='right')
    label(ax, 11.65, 2.1, 'put across CINT\nduring the conversion', ha='left')
    label(ax, 9.15, -1.65, 'CSNC cancels the sampling error (SNC).  CFIR1 and CFIR2 feed back the last two residues (second-order EF).\n'
          'CIIR and CINT add a leaky integral of the residue in front of the comparator (first-order CIFF).', size=9)
    fig.savefig(OUT + '/diagram_ns.png', dpi=170, facecolor='white')
    plt.close(fig)


sar()
ns()
