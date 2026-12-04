import os, sys, runpy
if not hasattr(os, 'fchmod'):
    os.fchmod = lambda fd, mode: None
tool = sys.argv[1]
sys.argv = sys.argv[1:]
runpy.run_path(tool, run_name='__main__')
