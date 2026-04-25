import serial
import serial.tools.list_ports
import time

print("=================================================")
print("  FPGA AES-128 UART CONSOLE - ARTY A7-100T       ")
print("=================================================")

# 1. Find the COM Port
ports = list(serial.tools.list_ports.comports())
if not ports:
    print("No COM ports found. Please plug in your Arty A7-100T via USB!")
    exit()

print("Available COM ports:")
for p in ports:
    print(f" - {p.device}: {p.description}")

if len(ports) == 1:
    port = ports[0].device
    print(f"Automatically selected {port}")
else:
    port = input("Type the COM port of your FPGA (e.g., COM3) and press Enter: ").strip()

# 2. Connect to the FPGA
try:
    # 115200 baud rate matches your Verilog code!
    ser = serial.Serial(port, 115200, timeout=3) 
    print(f"\n[+] Successfully connected to Arty A7-100T on {port}!")
except Exception as e:
    print(f"[-] Error connecting to {port}: {e}")
    print("Make sure no other programs (like Tera Term or Vivado Hardware Manager) are already using this port!")
    exit()

# 3. Chat Loop
while True:
    print("-" * 50)
    text = input("Enter text to encrypt/decrypt (or type 'quit'): ")
    
    if text.lower() == 'quit':
        break
        
    # AES-128 requires exactly 16 bytes. 
    # If your text is "nimish vihan" (12 letters), we add 4 spaces to the end.
    if len(text) < 16:
        padded_text = text.ljust(16, ' ')
    else:
        padded_text = text[:16] # Cut off if too long
        
    print(f"Sending 16 bytes to FPGA : '{padded_text}'")
    
    # Send to the FPGA over UART
    ser.write(padded_text.encode('utf-8'))
    
    # Wait a fraction of a second for the FPGA to encrypt, decrypt, and send back
    time.sleep(0.1) 
    
    # Read the 16 bytes returned by the FPGA
    response = ser.read(16)
    
    if len(response) == 0:
        print("\n[-] NO RESPONSE FROM FPGA!")
        print("Did you program the board in Vivado yet? (Click Generate Bitstream -> Open Hardware Manager -> Program Device)")
    else:
        decoded_response = response.decode('utf-8', errors='ignore')
        print(f"\n>>> FPGA Decrypted Result: '{decoded_response}'")
        
        if decoded_response == padded_text:
            print(">>> STATUS: MATCH! SUCCESS! The hardware works! <<<")
        else:
            print(">>> STATUS: ERROR! Output did not match. <<<")

ser.close()
