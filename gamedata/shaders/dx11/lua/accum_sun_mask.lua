function element_0(shader, t_base, t_second, t_detail)
	shader:begin("accum_mask", "dumb")
		:zb(true, false)
	shader:dx10color_write_enable(false, false, false, false)
end

function element_1(shader, t_base, t_second, t_detail)
	shader:begin("stub_notransform_t", "accum_sun_mask")
		:zb(false, false)
		:blend(true, blend.zero,blend.one)
	shader:dx10texture("s_position", "$user$position")
	shader:dx10sampler("smp_nofilter")
	shader:dx10color_write_enable(false, false, false, false)
end