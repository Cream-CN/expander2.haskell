import os,pty,select,time,re,fcntl,termios,struct,sys
cols,rows=110,30
pid,fd=pty.fork()
if pid==0:
    os.environ["TERM"]="xterm-kitty"; os.execv("./.build/expander2-hs",["x","--repl"])
fcntl.ioctl(fd,termios.TIOCSWINSZ,struct.pack("HHHH",rows,cols,0,0))
buf=b""
def drain(t=0.5):
    global buf
    end=time.time()+t
    while time.time()<end:
        r,_,_=select.select([fd],[],[],0.08)
        if r:
            try:buf+=os.read(fd,65536)
            except OSError:break
strip=lambda b: re.sub(r"\x1b\[[0-9;?]*[a-zA-Z]","",b.decode("utf8","replace")).replace("\r","")
def send(s,wait=0.4):
    os.write(fd,s.encode());time.sleep(wait);drain(wait)
drain(1.0); send("help\r",1.0)
send("/up2dbms-v2\r")
send("\x05");send("\x15");send("(0,0)(1,1)")
send("\r");send("\r",1.0)
t=strip(buf)
print("alive:", os.waitpid(pid, os.WNOHANG)[0]==0)
print("含无法展开:", "无法展开" in t, "| 含展开异常:", "展开异常" in t, "| 含部分展开:", "部分展开" in t)
print([l for l in t.split("\n") if "无法展开" in l or "展开异常" in l][-3:])
send("quit\r",0.5)
os.close(fd)
