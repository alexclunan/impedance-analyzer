"""Prepare an instrument over its existing Ethernet register/SPI service."""

import iza_ctrl
from . import dac_state


def prepare_session(ctrl, *, force_init=False):
    """Return a status message and any new DAC FIFO checks."""
    system = ctrl.reg_read(iza_ctrl.R_SYS_CTRL)
    needs_run = system & iza_ctrl.SYS_CORE_MASK != iza_ctrl.SYS_RUN
    needs_dac = True
    needs_adc = True
    if system & (1 << iza_ctrl.B_DAC_CHIP_NRST) and not force_init:
        fmt = ctrl.dac_read(dac_state.FORMAT_REG)
        if fmt is None or fmt == 0xFF:
            raise iza_ctrl.CtrlError("DAC did not answer. Check converter power and retry.")
        needs_dac = (fmt & dac_state.BUS_WIDTH_MASK) != dac_state.BYTE_MODE
        if not needs_dac:
            if ctrl.adc_read(0x01) != 0x50:
                raise iza_ctrl.CtrlError("AD9467 chip ID did not match. Check the ADC connection.")
            mode = ctrl.adc_read(0x14)
            power = ctrl.adc_read(0x08)
            if mode in (None, 0xFF) or power in (None, 0xFF):
                raise iza_ctrl.CtrlError("ADC setup could not be read. Check the ADC connection.")
            needs_adc = (mode & 0x13) != 0x01 or (power & 0x03) != 0
            if not needs_run and not needs_adc:
                return "Connected to configured instrument. Existing settings retained.", None

    # Once startup begins, return the instrument to its normal stopped state
    # on failure. This also makes the next attempt start from a known reset.
    try:
        result = None
        if needs_run:
            ctrl.run()
            if ctrl.reg_read(iza_ctrl.R_SYS_CTRL) & iza_ctrl.SYS_CORE_MASK != iza_ctrl.SYS_RUN:
                raise iza_ctrl.CtrlError("The FPGA did not enter its run state.")
        if needs_dac:
            result = ctrl.dac_init(2)
            if (not dac_state.init_checks_passed(result)
                    or ctrl.dac_read(dac_state.FORMAT_REG) != dac_state.BYTE_MODE):
                raise iza_ctrl.CtrlError("DAC byte mode or FIFO alignment check failed.")
        if needs_adc:
            if ctrl.adc_read(0x01) != 0x50:
                raise iza_ctrl.CtrlError("AD9467 chip ID did not match.")
            ctrl.adc_init("off")
            for addr, expected in ((0x08, 0x00), (0x14, 0x09), (0x0D, 0x00)):
                if ctrl.adc_read(addr) != expected:
                    raise iza_ctrl.CtrlError(f"ADC register 0x{addr:02X} did not retain its setup.")
    except Exception as exc:
        try:
            ctrl.reset_all()
        except Exception as reset_error:
            raise iza_ctrl.CtrlError(
                f"{exc} Stop / Reset could not be confirmed ({reset_error})."
            ) from exc
        raise iza_ctrl.CtrlError(f"{exc} Instrument stopped. Retry Initialize DAC + ADC.") from exc
    return "Instrument ready. DAC and ADC setup verified.", result
