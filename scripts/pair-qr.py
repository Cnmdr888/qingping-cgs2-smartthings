"""Read an enhanced commissioning payload from stdin. Do not save the pairing code."""
import sys
import qrcode

for line in sys.stdin:
    if line.startswith("QP_QR=MT:"):
        qr = qrcode.QRCode(border=4)
        qr.add_data(line.strip().split("=", 1)[1])
        qr.make(fit=True)
        qr.print_ascii(invert=True, tty=False)
        break
else:
    sys.exit("No commissioning payload received.")
