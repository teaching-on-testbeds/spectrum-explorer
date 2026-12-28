# Spectrum explorer

Files for the "Exploring the wireless spectrum" experiment, which uses [OpenWebRX+](https://github.com/luarvique/openwebrx) and a USRP B210 on a wireless testbed to look at the spectrum from a web browser. It only receives; it does not transmit.

- `start_openwebrx_powder.sh` installs and starts OpenWebRX+ on a POWDER fixed endpoint `nuc1` node (Ubuntu 22.04).
- `settings-powder.json` has the receiver settings, with 29 frequency ranges between 83 MHz and 5.23 GHz.

On the node, run:

```
git clone https://github.com/teaching-on-testbeds/spectrum-explorer.git
cd spectrum-explorer
sudo bash start_openwebrx_powder.sh settings-powder.json
```

Wait for `SETUP-DONE`. The receiver page is only available on the node itself, at port 8073, so use an SSH tunnel to reach it. On your own computer, run:

```
ssh -N -L 8073:127.0.0.1:8073 USERNAME@HOSTNAME
```

Then, open http://127.0.0.1:8073/ in your browser.
