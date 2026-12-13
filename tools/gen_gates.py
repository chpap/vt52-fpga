# Generates the simple SSI gate packages. Run: python3 tools/gen_gates.py rtl/ttl
import sys, os
out = sys.argv[1]
# name, title, ngates, ninputs, expr(template using inputs list), pinout comment, tpd
G = [
 ("sn7400","Quad 2-input NAND",4,2,"~({a})","1A1 1B2 1Y3 2A4 2B5 2Y6 GND7 3Y8 3A9 3B10 4Y11 4A12 4B13 VCC14",10),
 ("sn7402","Quad 2-input NOR",4,2,"~({o})","1Y1 1A2 1B3 2Y4 2A5 2B6 GND7 3A8 3B9 3Y10 4A11 4B12 4Y13 VCC14",10),
 ("sn7404","Hex inverter",6,1,"~({a})","1A1 1Y2 2A3 2Y4 3A5 3Y6 GND7 4Y8 4A9 5Y10 5A11 6Y12 6A13 VCC14",10),
 ("sn7408","Quad 2-input AND",4,2,"({a})","1A1 1B2 1Y3 2A4 2B5 2Y6 GND7 3Y8 3A9 3B10 4Y11 4A12 4B13 VCC14",15),
 ("sn7410","Triple 3-input NAND",3,3,"~({a})","1A1 1B2 2A3 2B4 2C5 2Y6 GND7 3Y8 3A9 3B10 3C11 1Y12 1C13 VCC14",10),
 ("sn7411","Triple 3-input AND",3,3,"({a})","1A1 1B2 2A3 2B4 2C5 2Y6 GND7 3Y8 3A9 3B10 3C11 1Y12 1C13 VCC14",15),
 ("sn7420","Dual 4-input NAND",2,4,"~({a})","1A1 1B2 NC3 1C4 1D5 1Y6 GND7 2Y8 2A9 2B10 NC11 2C12 2D13 VCC14",10),
 ("sn7427","Triple 3-input NOR",3,3,"~({o})","1A1 1B2 2A3 2B4 2C5 2Y6 GND7 3Y8 3A9 3B10 3C11 1Y12 1C13 VCC14",10),
 ("sn7430","8-input NAND",1,8,"~({a})","A1 B2 C3 D4 E5 F6 GND7 Y8 NC9 NC10 G11 H12 NC13 VCC14",10),
 ("sn7432","Quad 2-input OR",4,2,"({o})","1A1 1B2 1Y3 2A4 2B5 2Y6 GND7 3Y8 3A9 3B10 4Y11 4A12 4B13 VCC14",14),
 ("sn7437","Quad 2-input NAND buffer",4,2,"~({a})","same pinout as 7400",13),
 ("sn7440","Dual 4-input NAND buffer",2,4,"~({a})","same pinout as 7420",13),
 ("sn7486","Quad 2-input XOR",4,2,"({x})","1A1 1B2 1Y3 2A4 2B5 2Y6 GND7 3Y8 3A9 3B10 4Y11 4A12 4B13 VCC14",17),
 ("sn74h10","Triple 3-input NAND, high speed (74H)",3,3,"~({a})","pinout as 7410",6),
 ("sn74h11","Triple 3-input AND, high speed (74H)",3,3,"({a})","pinout as 7410",8),
]
# open-collector variants: output is 0 or z; board pull-ups make it 1
OC = [
 ("sn7401","Quad 2-input NAND, open collector",4,2,"~({a})","1Y1 1A2 1B3 2Y4 2A5 2B6 GND7 3A8 3B9 3Y10 4A11 4B12 4Y13 VCC14",35),
 ("sn7403","Quad 2-input NAND, open collector",4,2,"~({a})","pinout as 7400",35),
 ("sn7405","Hex inverter, open collector",6,1,"~({a})","pinout as 7404",35),
 ("sn7438","Quad 2-input NAND buffer, open collector",4,2,"~({a})","pinout as 7400",18),
 ("sn7406","Hex inverter buffer/driver, open collector, 30 V",6,1,"~({a})","pinout as 7404",15),
]
letters="ABCDEFGH"
# Parts that appear on the VT52 schematics go in rtl/ttl; the rest go in rtl/ttl/extra.
USED = {"sn7400","sn7402","sn7404","sn7406","sn7410","sn7430","sn74h10","sn74h11"}
def mk(name,title,n,k,expr,pins,tpd,oc):
    single = (n==1)
    ins=[]; outs=[]; body=[]
    for g in range(1,n+1):
        sfx = "" if single else str(g)
        iv=[f"{letters[i]}{sfx}" for i in range(k)]
        ins+=iv; y=f"Y{sfx}"; outs.append(y)
        e=expr.format(a=" & ".join(iv), o=" | ".join(iv), x=" ^ ".join(iv))
        if oc:
            body.append(f"  assign #TPD {y} = ({e}) ? 1'bz : 1'b0;")
        else:
            body.append(f"  assign #TPD {y} = {e};")
    s=f"""`timescale 1ns/1ps
// {name.upper()[2:]}: {title}{' (open collector: drives 0 or z, needs a pullup)' if oc else ''}
// Pinout (DIP-14): {pins}
// Port names follow the TI data sheet with the gate number moved to the end (1A -> A1).
module {name} #(parameter TPD = {tpd}) (
  input  wire {', '.join(ins)},
  output {'tri ' if oc else 'wire'} {', '.join(outs)}
);
""" + "\n".join(body) + "\nendmodule\n"
    d = out if name in USED else os.path.join(out, "extra")
    os.makedirs(d, exist_ok=True)
    open(os.path.join(d, name + ".v"), "w").write(s)
for g in G: mk(*g,False)
for g in OC: mk(*g,True)
