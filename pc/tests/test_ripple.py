import unittest
from unittest.mock import Mock
from iza_ctrl import IzaCtrl, CtrlError, R_ANALOG

class TestRipple(unittest.TestCase):
    def test_coefficient_sum(self):
        from fir_design import supports_receiver_gain
        for taps in ([-3, 11], [1], [-1, 1025]):
            self.assertTrue(supports_receiver_gain(taps))
        for taps in ([0], [-1], [2, 3], [1] * 999):
            self.assertFalse(supports_receiver_gain(taps))

    def test_only_supported_rate_grid(self):
        for rate in (1000, 2000, 4000, 8000):
            self.assertEqual(IzaCtrl.check_rate(rate), rate)
        for rate in (1001, 1500, 2048, 4096, 7999):
            with self.assertRaises(CtrlError):
                IzaCtrl.check_rate(rate)

    def test_controls_preserve_gain_and_other_bits(self):
        for mask,h,freeze,relearn in ((0,8,False,False),(3,10,True,True),(15,8,True,False)):
            ctrl=Mock()
            old=0xa50307f9
            expected=0xa5030009 | mask<<4 | (h==10)<<8 | freeze<<9 | (not relearn)<<10
            ctrl.reg_read.side_effect=[old,expected]
            self.assertEqual(IzaCtrl.set_ripple(ctrl,mask,h,freeze,relearn),expected)
            ctrl.reg_write.assert_called_once_with(R_ANALOG,expected)

    def test_reject_invalid_and_readback_failure(self):
        ctrl=Mock()
        for mask,h in [(16,8),(-1,10),(0,9)]:
            with self.assertRaises(CtrlError):
                IzaCtrl.set_ripple(ctrl,mask,h)
        ctrl.reg_write.assert_not_called()
        ctrl.reg_read.return_value=0
        with self.assertRaises(CtrlError):
            IzaCtrl.set_ripple(ctrl,1)
