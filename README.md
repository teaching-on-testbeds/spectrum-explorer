# Spectrum explorer

Files for the "Exploring the wireless spectrum" experiment, which uses [OpenWebRX+](https://github.com/luarvique/openwebrx) and a USRP software-defined radio on a wireless testbed to look at the spectrum from a web browser. It only receives; it does not transmit.

- `start_openwebrx_powder.sh` installs and starts OpenWebRX+ on a POWDER fixed endpoint `nuc1` node (Ubuntu 22.04).
- `start_openwebrx_cosmos.sh` installs and starts OpenWebRX+ on a COSMOS `bed` node with a USRP-2974, such as `sdr2-s1-lg1` (Ubuntu 24.04, `ubuntu2404-uhd4.9-gr3.10.ndz` image).
- `settings-powder.json` and `settings-cosmos.json` have the receiver settings, with 29 frequency ranges between 83 MHz and 5.23 GHz.

On the node, download the files:

```
git clone https://github.com/teaching-on-testbeds/spectrum-explorer.git
cd spectrum-explorer
```

Then, on POWDER, run:

```
sudo bash start_openwebrx_powder.sh settings-powder.json
```

or on COSMOS, run:

```
bash start_openwebrx_cosmos.sh settings-cosmos.json
```

Wait for `SETUP-DONE`. The receiver page is only available on the node itself, at port 8073, so use an SSH tunnel to reach it. For POWDER, run this on your own computer:

```
ssh -N -L 8073:127.0.0.1:8073 USERNAME@HOSTNAME
```

For COSMOS, run:

```
ssh -N -J USERNAME@bed.cosmos-lab.org -L 8073:127.0.0.1:8073 root@sdr2-s1-lg1.bed.cosmos-lab.org
```

Then, open http://127.0.0.1:8073/ in your browser.
