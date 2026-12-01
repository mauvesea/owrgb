#!/usr/bin/env python3
"""Headless integration checks for the half-width overworld bag.

Run from the repository root after `make owrgb.sgb`.
Requires PyBoy. Tests use an isolated emulator and never save SRAM.
"""
from pathlib import Path
from tempfile import TemporaryDirectory
from shutil import copyfile
from pyboy import PyBoy

scratch = TemporaryDirectory(prefix="owrgb-bag-test-")
test_rom = Path(scratch.name) / "owrgb.sgb"
copyfile("owrgb.sgb", test_rom)
symbols={}
for line in Path('owrgb.sym').read_text().splitlines():
 if line and ':' in line.split()[0]:
  pair,name=line.split(maxsplit=1);bank,addr=pair.split(':');symbols[name]=(int(bank,16),int(addr,16))
def setv(p,name,value):p.memory[symbols[name][1]]=value
def call(p,name):
 bank,addr=symbols[name];p.memory[0x2000]=bank;setv(p,'hLoadedROMBank',bank)
 p.memory[0xffff]=0;p.memory[0xff40]=0
 p.memory[0xd000:0xd002]=[0x18,0xfe];p.memory[0xdffc:0xdffe]=[0,0xd0]
 p.register_file.SP=0xdffc;p.register_file.PC=addr;p.tick(120,False)
 assert p.register_file.PC in (0xd000,0xd001),(name,hex(p.register_file.PC))
 assert p.register_file.SP==0xdffe,(name,hex(p.register_file.SP))
font=Path('gfx/font/half_width.1bpp').read_bytes();order='!"#♂♀&\'()×+,-./0123456789:;<=>?ÉABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_éabcdefghijklmnopqrstuvwxyz{¦}|‾'
def pixels(text,tiles):
 out=bytearray(tiles*16)
 for i,ch in enumerate(text):
  if ch==' ':continue
  offset=(order.index(ch)+1)*8
  for y in range(8):
   pos=(i//2)*16+y*2
   out[pos]=out[pos+1]=out[pos] | (font[offset+y]>>(4 if i%2 else 0))
 return bytes(out)
def check(p,tile,text,count):
 count=min(count,(len(text)+1)//2)
 if count==0:return
 actual=bytes(p.memory[0x8800+(tile-0x80)*16:0x8800+(tile-0x80+count)*16])
 assert actual==pixels(text,count),(tile,text,actual.hex(),pixels(text,count).hex())

p=PyBoy(str(test_rom),window='null',sound_emulated=False);p.tick(500,False)
for n in ['wDynamicDialogue','wDialogueHalfCursor','wDialogueSavedScreens','wDialogueFace','wKeepDialogueFace','wHalfWidthBag','wStatusFlags4','wMenuItemToSwap','wListScrollOffset','wBagStaging','wBagMapOnly','wCurrentMenuItem']:
 setv(p,n,0)
setv(p,'wTopMenuItemY',4);setv(p,'wTopMenuItemX',5)
p.memory[symbols['wEventFlags'][1]:symbols['wEventFlags'][1]+5]=[255]*5
p.memory[symbols['wPlayerName'][1]:symbols['wPlayerName'][1]+4]=[0x91,0x84,0x83,0x50]
setv(p,'hAutoBGTransferDest',0);p.memory[symbols['hAutoBGTransferDest'][1]+1]=0x9c
setv(p,'wListMenuID',3)
items=[(1,1,'MASTER BALL'),(0x10,9,'FULL RESTORE'),(0x0d,10,'ICE HEAL'),(0x0e,99,'AWAKENING'),(2,12,'ULTRA BALL'),(3,32,'GREAT BALL'),(4,3,'POKé BALL')]
ptr=symbols['wNumBagItems'][1];data=[len(items)]+[v for item,qty,_ in items for v in (item,qty)]+[255]
p.memory[ptr:ptr+len(data)]=data
address=symbols['wListPointer'][1];p.memory[address:address+2]=[ptr&255,ptr>>8]
call(p,'BeginHalfWidthBag');startfont=bytes(p.memory[0x8a40:0x8ba0])
for y in range(18):
 src=symbols['wTileMap'][1]+y*20;dst=0x9c00+y*32
 p.memory[dst:dst+20]=p.memory[src:src+20]
uploads=[];publishes=[];timings=[];oldmap=None;oldglyphs={}
p.hook_register(*symbols['UploadBagRow'],lambda _:uploads.append(p.memory[symbols['wBagRenderSlot'][1]]),None)
def before_publish(_):
 if oldmap is not None:
  assert bytes(p.memory[0x9c00:0xa000])==oldmap,'Visible tilemap changed before transaction commit'
  for tile,data in oldglyphs.items():
   assert bytes(p.memory[0x8800+(tile-0x80)*16:0x8800+(tile-0x80+1)*16])==data,('Visible glyph overwritten before map flip',hex(tile))
 publishes.append(1)
p.hook_register(*symbols['PublishBagWindow'],before_publish,None)
def during_row(_):
 if p.memory[0xff40]&0x80:
  timings.append((p.memory[0xff44],p.memory[0xff41]&3))
p.hook_register(*symbols['CopyBagRect.row'],during_row,None)
p.hook_register(*symbols['CopyBagRect.copied'],during_row,None)
p.hook_register(*symbols['CopyBagRowNow.copied'],during_row,None)
done=[False]
def returned(_):
 done[0]=True
 p.register_file.PC=0xd000
 assert p.register_file.SP==0xdffe,hex(p.register_file.SP)
p.hook_register(0,0x100,returned,None)
def draw(offset,lcd=False):
 global oldmap,oldglyphs
 setv(p,'wListScrollOffset',offset)
 oldmap=bytes(p.memory[0x9c00:0xa000])
 oldglyphs={}
 for y in range(3,12):
  for tile in oldmap[y*32+5:y*32+19]:
   if 0x80<=tile<0xa4 or 0xba<=tile<0xc4 or 0xc8<=tile<0xd6:
    oldglyphs[tile]=bytes(p.memory[0x8800+(tile-0x80)*16:0x8800+(tile-0x80+1)*16])
 before=len(uploads)
 bank,addr=symbols['DrawHalfWidthBagEntries'];p.memory[0x2000]=bank;setv(p,'hLoadedROMBank',bank)
 p.memory[0xffff]=1 if lcd else 0;p.memory[0xff40]=0x91 if lcd else 0
 p.memory[0xd000:0xd002]=[0x18,0xfe];p.memory[0xdffc:0xdffe]=[0,1]
 p.memory[0xd010:0xd014]=[0xfb,0xc3,addr&255,addr>>8]
 p.register_file.SP=0xdffc;p.register_file.PC=0xd010
 done[0]=False
 frames=0
 while frames<25:
  p.tick(1,False);frames+=1
  if done[0]:break
 assert done[0],hex(p.register_file.PC)
 assert bytes(p.memory[0x8a40:0x8ba0])==startfont
 for row in range(4):
  index=offset+row;y=4+2*row
  if index>len(items):continue
  addr=symbols['wTileMap'][1]+y*20+6;tile=p.memory[addr]
  if index==len(items):check(p,tile,'CANCEL',3);break
  _,qty,text=items[index];check(p,tile,text,(len(text)+1)//2)
  qtile=p.memory[addr+28];check(p,qtile,'×'+str(qty).rjust(2),2)
 for y in range(2,14):
  src=symbols['wTileMap'][1]+y*20+4;dst=0x9c00+y*32+4
  assert p.memory[src:src+16]==p.memory[dst:dst+16],y
 return len(uploads)-before,frames
assert draw(0)[0]==4
assert draw(0)[0]==0
for offset in (1,2,3,4,3,2,1,0):
 count,frames=draw(offset,True)
 assert count<=1,(offset,count)
 assert frames<=4,(offset,frames)
 print('scroll',offset,'uploads',count,'frames',frames)
assert all(mode==1 for ly,mode in timings),timings
# SELECT reorder: existing cached rows should only remap, without uploading.
items[0],items[1]=items[1],items[0]
data=[len(items)]+[v for item,qty,_ in items for v in (item,qty)]+[255];p.memory[ptr:ptr+len(data)]=data
assert draw(0,True)[0]==0
# Change two quantities, as happens when SELECT redistributes duplicate stacks.
items[0]=(items[0][0],98,items[0][2]);items[1]=(items[1][0],97,items[1][2])
data=[len(items)]+[v for item,qty,_ in items for v in (item,qty)]+[255];p.memory[ptr:ptr+len(data)]=data
assert draw(0,True)[0]==2
setv(p,'wTextBoxID',6);call(p,'DisplayTextBoxID');check(p,0xc4,'USE',2);check(p,0xc6,'TOSS',2)
oldmap=None
# Skip frame waits in this synthetic action-return test (no normal ISR installed).
def skip_delay(_):
 sp=p.register_file.SP;p.register_file.PC=p.memory[sp]|(p.memory[sp+1]<<8);p.register_file.SP=sp+2
p.hook_register(*symbols['Delay3'],skip_delay,None)
font_calls=[]
p.hook_register(*symbols['LoadFontTilePatterns'],lambda _:font_calls.append(1),None)
p.hook_register(*symbols['RestoreStartMenuFont'],lambda _:font_calls.append(2),None)
setv(p,'wCurrentMenuItem',1);call(p,'EndHalfWidthBag')
assert font_calls==[],font_calls
assert bytes(p.memory[0x8a40:0x8ba0])==startfont
assert p.memory[symbols['wCurrentMenuItem'][1]]==1
p.stop(save=False)
print('PASS: atomic side-menu copies fit VBlank, cached scroll uploads <=1 row in <=4 frames, SELECT remaps/requantities, USE/TOSS and item transition keep the half-width Start Menu')

for pending in (0,1):
 p=PyBoy(str(test_rom),window='null',sound_emulated=False);p.tick(500,False)
 setv(p,'wBagItemFontPending',pending);setv(p,'wDynamicDialogue',0)
 seen=[]
 def fade(_):
  seen.append('fade');p.memory[0xff47]=0
  sp=p.register_file.SP;p.register_file.PC=p.memory[sp]|(p.memory[sp+1]<<8);p.register_file.SP=sp+2
 def font_ready(_):
  assert p.memory[0xff47]==0
  seen.append('font')
 def party_ready(_):seen.append('party');p.register_file.PC=0xd000
 p.hook_register(*symbols['GBPalWhiteOutWithDelay3'],fade,None)
 p.hook_register(*symbols['LoadFontTilePatterns'],font_ready,None)
 p.hook_register(*symbols['PartyMenuInit'],party_ready,None)
 p.memory[0xffff]=0;p.memory[0xff40]=0;p.memory[0xd000:0xd002]=[0x18,0xfe]
 p.register_file.SP=0xdffc;p.register_file.PC=symbols['DisplayPartyMenu'][1]
 p.tick(120,False)
 assert seen==(['fade','font','party'] if pending else ['fade','party']),seen
 assert p.memory[symbols['wBagItemFontPending'][1]]==0
 p.stop(save=False)
print('PASS: item-to-party font restoration happens only after the palette is white; ordinary party screens avoid redundant loads')

for entry, fade_symbol in [('ShowPokedexMenu', 'GBPalWhiteOut'), ('LoadTownMap', 'GBPalWhiteOutWithDelay3')]:
 p=PyBoy(str(test_rom),window='null',sound_emulated=False);p.tick(500,False)
 setv(p,'wBagItemFontPending',1);setv(p,'wDynamicDialogue',0)
 seen=[]
 def faded(_):
  seen.append('fade');p.memory[0xff47]=0
  sp=p.register_file.SP;p.register_file.PC=p.memory[sp]|(p.memory[sp+1]<<8);p.register_file.SP=sp+2
 def restored(_):
  assert p.memory[0xff47]==0
  seen.append('font')
 def screen(_):seen.append('screen');p.register_file.PC=0xd000
 p.hook_register(*symbols[fade_symbol],faded,None)
 p.hook_register(*symbols['LoadFontTilePatterns'],restored,None)
 p.hook_register(*symbols['ClearScreen'],screen,None)
 bank,addr=symbols[entry];p.memory[0x2000]=bank;setv(p,'hLoadedROMBank',bank)
 p.memory[0xffff]=0;p.memory[0xff40]=0;p.memory[0xd000:0xd002]=[0x18,0xfe]
 p.register_file.SP=0xdffc;p.register_file.PC=addr;p.tick(120,False)
 assert seen==['fade','font','screen'],(entry,seen)
 p.stop(save=False)
print('PASS: Pokedex and Town Map restore the font behind their fade-out')
scratch.cleanup()
