# Ursina: Entities, moved from Python, as its handbook does it
import os, sys
from panda3d.core import loadPrcFileData; loadPrcFileData('', 'window-type none\naudio-library-name null')
from ursina import Entity, Ursina, scene as top, destroy
from scene import *
app = Ursina(window_type='none', development_mode=False)

def rows(n): return [Entity(model='cube', position=at(i)) for i in range(n)]
def turn():
    l = rows(things)
    def frame(t):
        b = math.degrees(t * 0.5)
        for i, o in enumerate(l): o.rotation = (math.degrees(t + i), b, 0)
        top.get_bounds(); return round(sum(o.get_mat(top).get_cell(3, 0) for o in l[:100]), 3)
    return frame
def wave():
    l = rows(things)
    def frame(t):
        for i, o in enumerate(l): o.position = spot(i, t)
        top.get_bounds(); return round(sum(o.get_mat(top).get_cell(3, 2) for o in l[:100]), 3)
    return frame
def groups():
    g = []
    for i in range(things):
        if i % 50 == 0: g.append(Entity(position=at(i)))
        else: Entity(model='cube', parent=g[-1], position=(i % 7 - 3, i % 5 - 2, i % 3 - 1))
    def frame(t):
        b = math.degrees(t * 0.5)
        for i, o in enumerate(g): o.rotation = (math.degrees(t + 50 * i), b, 0)
        top.get_bounds(); return round(sum(o.get_mat(top).get_cell(3, 0) for o in g[:100]), 3)
    return frame
def make(): return lambda t: len(rows(things))
run('Ursina', {'turn': turn, 'wave': wave, 'groups': groups, 'make': make})
