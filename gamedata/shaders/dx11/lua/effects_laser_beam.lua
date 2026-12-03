-- Laser beams (CRenderTarget::draw_laser_beams, PhaseTracers.cpp): additive, no depth buffer, the shader tests the scene depth itself

function element_0(shader, t_base, t_second, t_detail)
	shader:begin("effects_laser_beam", "effects_laser_beam")
		:zb(false, false)
		:blend(true, blend.one, blend.one)
	shader:dx10texture("s_position", "$user$position")
	shader:dx10sampler("smp_nofilter")
end

function element_1(shader, t_base, t_second, t_detail)
	shader:begin("effects_laser_beam", "effects_laser_beam")
		:zb(false, false)
		:blend(true, blend.one, blend.one)
	shader:dx10texture("s_position", "$user$position")
	shader:dx10sampler("smp_nofilter")
end
