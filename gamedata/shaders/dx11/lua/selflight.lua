function normal(shader, t_base, t_second, t_detail)
	shader:begin("dumb", "dumb")
		:zb(false,false)
		:blend(true,blend.zero,blend.one)
		:sorting(2, false)

	shader:dx10texture("s_base", t_base)
	shader:dx10sampler("smp_base")
end