# Bewegungen

Diese Liste schreibt `pipeline/s15_library.py pack` aus `app/data/motion.mwd`: 350 Clips, zusammen 76 Minuten.
Was bei welcher Quelle zu nennen ist, steht in [SOURCES.md](../SOURCES.md).

`@walk`, `@talk`, `@stand`, `@wait` und `@sit` sind keine Clips, sondern eine Wahl: Der Mensch geht, redet, steht, wartet oder sitzt auf die eigene Art.
Bei `@stand` bleiben Fußstellung, tragendes Bein und Haltung einer Person in jeder Szene gleich. Manche falten dabei die Hände oder stützen eine auf die Hüfte.
Bei `@wait` schaut jemand auf die Uhr, hält Ausschau, stützt die Hände auf die Hüfte, macht einen Schritt und steht wieder still; `energy` sagt, wie ungeduldig (0 bis 1).
`_m` und `_w` am Ende heißen: von einem Mann oder einer Frau aufgenommen. Beides passt auf jeden Körper.

| Quelle | Lizenz | Clips |
|---|---|---|
| Rocketbox | MIT | 112 |
| Schreiber | CC-BY-4.0 | 56 |
| Quaternius | CC0-1.0 | 49 |
| ACCAD | CC-BY-3.0 | 37 |
| CMU | CMU | 34 |
| BEAT | Apache-2.0 | 27 |
| Kimodo | free (made with Kimodo) | 20 |
| O3DE | Apache-2.0 or MIT | 11 |
| Rocketbox | MIT, Apache-2.0 | 2 |
| CMU | CMU, MIT | 2 |

## Stehen

| Name | Dauer | Schleife | Quelle | Lizenz |
|---|---|---|---|---|
| `arms_folded` | 2,5 s | ja | Quaternius UAL2 Idle_FoldArms_Loop | CC0-1.0 |
| `breathe_m` | 16,2 s | ja | Rocketbox m_idle_breathe_03 | MIT |
| `breathe_w` | 11,1 s | ja | Rocketbox f_idle_breathe_03 | MIT |
| `crouch_idle` | 3,0 s | ja | Quaternius UAL1 Crouch_Idle_Loop | CC0-1.0 |
| `idle_torch` | 1,3 s | ja | Quaternius UAL1 Idle_Torch_Loop | CC0-1.0 |
| `lean_rail` | 2,5 s | ja | Quaternius UAL2 Idle_Rail_Loop | CC0-1.0 |
| `look_around2_m` | 12,4 s |  | Rocketbox m_idle_look_around_03 | MIT |
| `look_around2_w` | 4,9 s |  | Rocketbox f_idle_look_around_03 | MIT |
| `look_around_m` | 4,7 s |  | Rocketbox m_idle_look_around_01 | MIT |
| `look_around_w` | 4,5 s |  | Rocketbox f_idle_look_around_01 | MIT |
| `pistol_idle` | 1,7 s | ja | Quaternius UAL1 Pistol_Idle_Loop | CC0-1.0 |
| `roll_head_m` | 7,7 s |  | Rocketbox m_idle_roll_head_01 | MIT |
| `roll_head_w` | 8,7 s |  | Rocketbox f_idle_roll_head_01 | MIT |
| `scratch_head_m` | 5,0 s |  | Rocketbox m_idle_scratch_head_01 | MIT |
| `scratch_head_w` | 4,0 s |  | Rocketbox f_idle_scratch_head_01 | MIT |
| `stand2_m` | 31,7 s | ja | Rocketbox m_idle_neutral_06 | MIT |
| `stand2_w` | 46,6 s | ja | Rocketbox f_idle_neutral_06 | MIT |
| `stand3_m` | 29,8 s | ja | Rocketbox m_idle_neutral_07 | MIT |
| `stand3_w` | 47,6 s | ja | Rocketbox f_idle_neutral_07 | MIT |
| `stand_m` | 36,5 s | ja | Rocketbox m_idle_neutral_04 | MIT |
| `stand_w` | 29,8 s | ja | Rocketbox f_idle_neutral_04 | MIT |
| `stretch_m` | 6,7 s |  | Rocketbox m_idle_stretch_arms_01 | MIT |
| `stretch_w` | 7,3 s |  | Rocketbox f_idle_stretch_arms_01 | MIT |
| `sword_idle` | 1,7 s |  | Quaternius UAL1 Sword_Idle | CC0-1.0 |
| `touch_face_m` | 6,0 s |  | Rocketbox m_idle_touch_face_01 | MIT |
| `touch_face_w` | 5,6 s |  | Rocketbox f_idle_touch_face_01 | MIT |
| `touch_hair_m` | 5,3 s |  | Rocketbox m_idle_touch_hair_01 | MIT |
| `touch_hair_w` | 5,2 s |  | Rocketbox f_idle_touch_hair_01 | MIT |
| `wait10_m` | 4,9 s |  | CMU 137_28 | CMU |
| `wait2_m` | 4,9 s |  | CMU 40_10 | CMU |
| `wait2_w` | 9,5 s |  | CMU 111_28 | CMU |
| `wait3_m` | 7,0 s |  | CMU 40_10 | CMU |
| `wait3_w` | 7,3 s |  | CMU 111_28 | CMU |
| `wait4_m` | 5,8 s |  | CMU 40_10 | CMU |
| `wait4_w` | 10,9 s |  | CMU 113_21 | CMU |
| `wait5_m` | 11,9 s |  | CMU 40_11 | CMU |
| `wait6_m` | 6,3 s |  | CMU 40_11 | CMU |
| `wait7_m` | 5,1 s |  | CMU 40_11 | CMU |
| `wait8_m` | 4,8 s |  | CMU 137_28 | CMU |
| `wait9_m` | 5,6 s |  | CMU 137_28 | CMU |
| `wait_m` | 46,5 s | ja | Rocketbox m_idle_waiting_01 | MIT |
| `wait_w` | 47,0 s | ja | Rocketbox f_idle_waiting_01 | MIT |
| `zombie_idle` | 1,4 s | ja | Quaternius UAL2 Zombie_Idle_Loop | CC0-1.0 |

## Reden

| Name | Dauer | Schleife | Quelle | Lizenz |
|---|---|---|---|---|
| `agree2_m` | 3,9 s |  | Rocketbox m_gestic_listen_accept_04 | MIT |
| `agree2_w` | 5,6 s |  | Rocketbox f_gestic_listen_accept_04 | MIT |
| `agree_m` | 3,7 s |  | Rocketbox m_gestic_listen_accept_01 | MIT |
| `agree_w` | 2,1 s |  | Rocketbox f_gestic_listen_accept_01 | MIT |
| `call_out` | 2,5 s |  | Quaternius UAL2 Idle_Rail_Call | CC0-1.0 |
| `cheer_m` | 6,2 s |  | Rocketbox m_wave_02 | MIT |
| `cheer_w` | 8,4 s |  | Rocketbox f_wave_02 | MIT |
| `clap_m` | 7,0 s |  | Rocketbox m_claphands_01 | MIT |
| `clap_w` | 16,0 s |  | Rocketbox f_claphands_01 | MIT |
| `disagree2_m` | 2,4 s |  | Rocketbox m_gestic_listen_deny_04 | MIT |
| `disagree2_w` | 3,7 s |  | Rocketbox f_gestic_listen_deny_04 | MIT |
| `disagree_m` | 3,0 s |  | Rocketbox m_gestic_listen_deny_01 | MIT |
| `disagree_w` | 3,2 s |  | Rocketbox f_gestic_listen_deny_01 | MIT |
| `invite_sit_m` | 4,4 s |  | Rocketbox m_invite_sit | MIT |
| `invite_sit_w` | 4,2 s |  | Rocketbox f_invite_sit | MIT |
| `laugh_m` | 16,6 s |  | Rocketbox m_gestic_laugh_loud | MIT |
| `laugh_w` | 10,4 s |  | Rocketbox f_gestic_laugh_loud | MIT |
| `listen2_m` | 30,2 s | ja | Rocketbox m_gestic_listen_neutral_03 | MIT |
| `listen2_w` | 19,3 s | ja | Rocketbox f_gestic_listen_neutral_03 | MIT |
| `listen_m` | 32,0 s | ja | Rocketbox m_gestic_listen_neutral_01 | MIT |
| `listen_relaxed_m` | 35,3 s | ja | Rocketbox m_gestic_listen_relaxed_01 | MIT |
| `listen_relaxed_w` | 29,0 s | ja | Rocketbox f_gestic_listen_relaxed_01 | MIT |
| `listen_w` | 20,9 s | ja | Rocketbox f_gestic_listen_neutral_01 | MIT |
| `moderate_m` | 32,6 s | ja | Rocketbox m_moderate_01 | MIT |
| `moderate_w` | 30,7 s | ja | Rocketbox f_moderate_01 | MIT |
| `phone_m` | 31,4 s | ja | Rocketbox m_cell_phone_talk_01 | MIT |
| `phone_w` | 40,6 s | ja | Rocketbox f_cell_phone_talk_01 | MIT |
| `present_left_m` | 22,7 s |  | Rocketbox m_gestic_presentation_left_01 | MIT |
| `present_left_w` | 16,5 s |  | Rocketbox f_gestic_presentation_left_01 | MIT |
| `present_right_m` | 25,3 s |  | Rocketbox m_gestic_presentation_right_01 | MIT |
| `present_right_w` | 14,5 s |  | Rocketbox f_gestic_presentation_right_01 | MIT |
| `shrug2_m` | 3,6 s |  | Rocketbox m_gestic_shrug_02 | MIT |
| `shrug2_w` | 4,7 s |  | Rocketbox f_gestic_shrug_02 | MIT |
| `shrug_m` | 1,9 s |  | Rocketbox m_gestic_shrug_01 | MIT |
| `shrug_w` | 1,9 s |  | Rocketbox f_gestic_shrug_01 | MIT |
| `sit_talk_m` | 22,0 s |  | Rocketbox m_sit_chair_idle_neutral_01, BEAT 1_wayne_0_5_5 | MIT, Apache-2.0 |
| `sit_talk_w` | 22,0 s |  | Rocketbox f_sit_chair_idle_neutral_01, BEAT 9_miranda_0_1_1 | MIT, Apache-2.0 |
| `speech_m1` | 72,7 s |  | BEAT 1_wayne_0_5_5 | Apache-2.0 |
| `speech_m10` | 68,3 s |  | BEAT 1_wayne_0_12_12 | Apache-2.0 |
| `speech_m11` | 74,0 s |  | BEAT 3_solomon_0_40_40 | Apache-2.0 |
| `speech_m12` | 51,1 s |  | BEAT 1_wayne_0_41_41 | Apache-2.0 |
| `speech_m13` | 61,8 s |  | BEAT 1_wayne_0_9_9 | Apache-2.0 |
| `speech_m2` | 69,8 s |  | BEAT 2_scott_0_1_1 | Apache-2.0 |
| `speech_m3` | 99,1 s |  | BEAT 2_scott_0_12_12 | Apache-2.0 |
| `speech_m4` | 81,9 s |  | BEAT 4_lawrence_0_20_20 | Apache-2.0 |
| `speech_m5` | 63,0 s |  | BEAT 1_wayne_0_20_20 | Apache-2.0 |
| `speech_m6` | 67,7 s |  | BEAT 2_scott_0_30_30 | Apache-2.0 |
| `speech_m7` | 33,4 s |  | BEAT 1_wayne_0_55_55 | Apache-2.0 |
| `speech_m8` | 71,9 s |  | BEAT 1_wayne_0_28_28 | Apache-2.0 |
| `speech_m9` | 79,7 s |  | BEAT 11_nidal_0_20_20 | Apache-2.0 |
| `speech_w1` | 56,6 s |  | BEAT 9_miranda_0_1_1 | Apache-2.0 |
| `speech_w10` | 64,7 s |  | BEAT 10_kieks_0_4_4 | Apache-2.0 |
| `speech_w11` | 78,8 s |  | BEAT 30_katya_0_3_3 | Apache-2.0 |
| `speech_w12` | 70,6 s |  | BEAT 21_ayana_0_9_9 | Apache-2.0 |
| `speech_w13` | 43,9 s |  | BEAT 6_carla_0_41_41 | Apache-2.0 |
| `speech_w14` | 91,9 s |  | BEAT 29_hanieh_0_4_4 | Apache-2.0 |
| `speech_w2` | 79,4 s |  | BEAT 6_carla_0_5_5 | Apache-2.0 |
| `speech_w3` | 72,4 s |  | BEAT 7_sophie_0_5_5 | Apache-2.0 |
| `speech_w4` | 61,1 s |  | BEAT 8_catherine_0_5_5 | Apache-2.0 |
| `speech_w5` | 77,4 s |  | BEAT 9_miranda_0_12_12 | Apache-2.0 |
| `speech_w6` | 58,4 s |  | BEAT 6_carla_0_20_20 | Apache-2.0 |
| `speech_w7` | 88,7 s |  | BEAT 23_hailing_0_4_4 | Apache-2.0 |
| `speech_w8` | 69,6 s |  | BEAT 30_katya_0_10_10 | Apache-2.0 |
| `speech_w9` | 68,3 s |  | BEAT 10_kieks_0_6_6 | Apache-2.0 |
| `talk2_m` | 34,2 s | ja | Rocketbox m_gestic_talk_neutral_02 | MIT |
| `talk2_w` | 22,8 s | ja | Rocketbox f_gestic_talk_neutral_02 | MIT |
| `talk3_m` | 36,6 s | ja | Rocketbox m_gestic_talk_neutral_03 | MIT |
| `talk3_w` | 21,3 s | ja | Rocketbox f_gestic_talk_neutral_03 | MIT |
| `talk4_m` | 51,9 s |  | Rocketbox m_gestic_talk_neutral_04 | MIT |
| `talk4_w` | 33,2 s |  | Rocketbox f_gestic_talk_neutral_04 | MIT |
| `talk5_m` | 34,7 s |  | Rocketbox m_gestic_talk_neutral_05 | MIT |
| `talk5_w` | 34,2 s |  | Rocketbox f_gestic_talk_neutral_05 | MIT |
| `talk_angry_m` | 33,2 s |  | Rocketbox m_gestic_talk_angry_02 | MIT |
| `talk_angry_w` | 34,9 s |  | Rocketbox f_gestic_talk_angry_02 | MIT |
| `talk_excited_m` | 18,5 s | ja | Rocketbox m_gestic_talk_excited_01 | MIT |
| `talk_excited_w` | 28,6 s | ja | Rocketbox f_gestic_talk_excited_01 | MIT |
| `talk_m` | 25,0 s | ja | Rocketbox m_gestic_talk_neutral_01 | MIT |
| `talk_nervous_m` | 26,0 s | ja | Rocketbox m_gestic_talk_nervous_01 | MIT |
| `talk_nervous_w` | 28,5 s | ja | Rocketbox f_gestic_talk_nervous_01 | MIT |
| `talk_relaxed_m` | 26,3 s | ja | Rocketbox m_gestic_talk_relaxed_01 | MIT |
| `talk_relaxed_w` | 19,9 s | ja | Rocketbox f_gestic_talk_relaxed_01 | MIT |
| `talk_sad_m` | 31,9 s | ja | Rocketbox m_gestic_talk_sad_01 | MIT |
| `talk_sad_w` | 29,7 s | ja | Rocketbox f_gestic_talk_sad_01 | MIT |
| `talk_w` | 20,7 s | ja | Rocketbox f_gestic_talk_neutral_01 | MIT |
| `think_m` | 13,5 s |  | Rocketbox m_gestic_thoughtful_01 | MIT |
| `think_w` | 9,5 s |  | Rocketbox f_gestic_thoughtful_01 | MIT |
| `wave_high_m` | 2,9 s |  | Rocketbox m_wave_01 | MIT |
| `wave_high_w` | 5,6 s |  | Rocketbox f_wave_01 | MIT |
| `wave_m` | 4,8 s |  | CMU 141_16, Rocketbox m_wave_01 | CMU, MIT |
| `wave_w` | 7,4 s |  | CMU 141_16, Rocketbox f_wave_01 | CMU, MIT |

## Sitzen

| Name | Dauer | Schleife | Quelle | Lizenz |
|---|---|---|---|---|
| `drive` | 1,7 s | ja | Quaternius UAL1 Driving_Loop | CC0-1.0 |
| `sit_down2_w` | 4,9 s |  | Rocketbox f_sit_down_chair_01 | MIT |
| `sit_down_m` | 2,9 s |  | Rocketbox m_sit_down_chair_01 | MIT |
| `sit_down_w` | 2,9 s |  | Rocketbox m_sit_down_chair_01 | MIT |
| `sit_look_around_m` | 8,7 s |  | Rocketbox m_sit_chair_idle_look_around | MIT |
| `sit_look_around_w` | 7,4 s |  | Rocketbox f_sit_chair_idle_look_around | MIT |
| `sit_m` | 35,6 s | ja | Rocketbox m_sit_chair_idle_neutral_01 | MIT |
| `sit_relaxed_m` | 35,9 s | ja | Rocketbox m_sit_chair_idle_relaxed_01 | MIT |
| `sit_relaxed_w` | 36,9 s | ja | Rocketbox f_sit_chair_idle_relaxed_01 | MIT |
| `sit_shrug_m` | 3,4 s |  | Rocketbox m_sit_chair_gestic_shrug_02 | MIT |
| `sit_shrug_w` | 3,5 s |  | Rocketbox f_sit_chair_gestic_shrug_02 | MIT |
| `sit_think_m` | 16,4 s |  | Rocketbox m_sit_chair_gestic_thoughtful | MIT |
| `sit_think_w` | 8,9 s |  | Rocketbox f_sit_chair_gestic_thoughtful | MIT |
| `sit_w` | 32,7 s | ja | Rocketbox f_sit_chair_idle_neutral_01 | MIT |
| `sit_wait_m` | 50,5 s | ja | Rocketbox m_sit_chair_idle_waiting_01 | MIT |
| `sit_wait_w` | 25,6 s | ja | Rocketbox f_sit_chair_idle_waiting_01 | MIT |
| `stand_up_m` | 2,5 s |  | Rocketbox m_sit_stand_up_chair_01 | MIT |
| `stand_up_w` | 2,6 s |  | Rocketbox f_sit_stand_up_chair_01 | MIT |

## Gehen

| Name | Dauer | Schleife | Quelle | Lizenz |
|---|---|---|---|---|
| `back_off` | 6,0 s |  | Kimodo back_off 0 | free (made with Kimodo) |
| `back_off2` | 6,0 s |  | Kimodo back_off 2 | free (made with Kimodo) |
| `crouch_walk` | 2,0 s | ja | Quaternius UAL1 Crouch_Fwd_Loop | CC0-1.0 |
| `start_walk_m` | 3,0 s |  | O3DE Walk1 | Apache-2.0 or MIT |
| `start_walk_m2` | 4,8 s |  | CMU 16_32 | CMU |
| `start_walk_w` | 3,4 s |  | O3DE WalkTurns1 | Apache-2.0 or MIT |
| `step_left_m` | 3,8 s | ja | ACCAD Male1 B22_SideStepLeft | CC-BY-3.0 |
| `step_left_w` | 1,4 s | ja | ACCAD Female1 B22_SideStepLeft | CC-BY-3.0 |
| `step_right_m` | 2,5 s | ja | ACCAD Male1 B23_SideStepRight | CC-BY-3.0 |
| `step_right_w` | 1,4 s | ja | ACCAD Female1 B23_SideStepRight | CC-BY-3.0 |
| `stop_walk_m` | 2,8 s |  | O3DE Snake1 | Apache-2.0 or MIT |
| `stop_walk_m2` | 2,9 s |  | CMU 16_34 | CMU |
| `turn_left_180_m` | 1,9 s |  | O3DE TurnOnSpot1 | Apache-2.0 or MIT |
| `turn_left_180_w` | 1,7 s |  | O3DE TurnOnSpot1 | Apache-2.0 or MIT |
| `turn_left_90_m` | 2,4 s |  | Rocketbox f_turn_left_90 | MIT |
| `turn_left_90_m2` | 2,6 s |  | O3DE TurnOnSpot1 | Apache-2.0 or MIT |
| `turn_left_90_w` | 2,4 s |  | Rocketbox m_turn_left_90 | MIT |
| `turn_left_90_w2` | 1,6 s |  | O3DE TurnOnSpot1 | Apache-2.0 or MIT |
| `turn_left_walk_m` | 1,6 s |  | Rocketbox m_turn_left_120_to_walk | MIT |
| `turn_left_walk_w` | 2,1 s |  | Rocketbox f_turn_left_120_to_walk | MIT |
| `turn_right_180_m` | 1,6 s |  | O3DE TurnOnSpot1 | Apache-2.0 or MIT |
| `turn_right_180_w` | 1,9 s |  | O3DE TurnOnSpot1 | Apache-2.0 or MIT |
| `turn_right_90_m` | 2,8 s |  | Rocketbox m_turn_right_90 | MIT |
| `turn_right_90_m2` | 1,7 s |  | O3DE TurnOnSpot1 | Apache-2.0 or MIT |
| `turn_right_90_w` | 2,4 s |  | Rocketbox f_turn_right_90 | MIT |
| `turn_right_90_w2` | 1,4 s |  | O3DE TurnOnSpot1 | Apache-2.0 or MIT |
| `turn_right_walk_m` | 1,0 s |  | Rocketbox m_turn_right_120_to_walk | MIT |
| `turn_right_walk_w` | 1,1 s |  | Rocketbox f_turn_right_120_to_walk | MIT |
| `walk_angry` | 3,4 s | ja | Kimodo angry_stomp 1 | free (made with Kimodo) |
| `walk_back_m` | 1,2 s | ja | ACCAD Male1 B6_WalkBackwards | CC-BY-3.0 |
| `walk_back_m2` | 1,1 s | ja | ACCAD Male2 B5_WalkBackwards | CC-BY-3.0 |
| `walk_back_w` | 1,3 s | ja | ACCAD Female1 B05_WalkBackwards | CC-BY-3.0 |
| `walk_box_m` | 1,2 s | ja | ACCAD Male1 B20_WalkWithBox | CC-BY-3.0 |
| `walk_box_w` | 1,3 s | ja | ACCAD Female1 B20_WalkWithBox | CC-BY-3.0 |
| `walk_bruised_m` | 1,3 s | ja | Rocketbox m_walk_bruised | MIT |
| `walk_carry` | 2,0 s | ja | Quaternius UAL2 Walk_Carry_Loop | CC0-1.0 |
| `walk_curve_left_m` | 3,7 s |  | CMU 16_12 | CMU |
| `walk_curve_right_m` | 4,0 s |  | CMU 16_14 | CMU |
| `walk_drunk` | 8,0 s |  | Kimodo walk_drunk 0 | free (made with Kimodo) |
| `walk_drunk2` | 8,0 s |  | Kimodo walk_drunk 2 | free (made with Kimodo) |
| `walk_hurt` | 4,5 s | ja | Kimodo walk_hurt 1 | free (made with Kimodo) |
| `walk_hurt2` | 1,5 s | ja | Kimodo walk_hurt 3 | free (made with Kimodo) |
| `walk_hurt_w` | 1,2 s | ja | Rocketbox f_walk_injured | MIT |
| `walk_m1` | 4,8 s | ja | Schreiber and Moissenet 2019 2014034 C4 | CC-BY-4.0 |
| `walk_m2` | 4,5 s | ja | Schreiber and Moissenet 2019 2015002 C4 | CC-BY-4.0 |
| `walk_m3` | 4,5 s | ja | Schreiber and Moissenet 2019 2014052 C4 | CC-BY-4.0 |
| `walk_m4` | 3,6 s | ja | Schreiber and Moissenet 2019 2014024 C4 | CC-BY-4.0 |
| `walk_m5` | 4,4 s | ja | Schreiber and Moissenet 2019 2014006 C4 | CC-BY-4.0 |
| `walk_m6` | 4,3 s | ja | Schreiber and Moissenet 2019 2015041 C4 | CC-BY-4.0 |
| `walk_m7` | 5,2 s | ja | Schreiber and Moissenet 2019 2014009 C4 | CC-BY-4.0 |
| `walk_m8` | 5,0 s | ja | Schreiber and Moissenet 2019 2015042 C4 | CC-BY-4.0 |
| `walk_scared` | 4,8 s | ja | Kimodo scared_look 7 | free (made with Kimodo) |
| `walk_sneak` | 7,0 s | ja | Kimodo walk_sneak 0 | free (made with Kimodo) |
| `walk_stand_m` | 7,7 s |  | CMU 104_19 | CMU |
| `walk_tired` | 5,9 s | ja | Kimodo tired_trudge 1 | free (made with Kimodo) |
| `walk_tired2` | 4,3 s | ja | Kimodo tired_more 8 | free (made with Kimodo) |
| `walk_to_run_m` | 2,7 s |  | ACCAD Male1 C05_WalkToRun | CC-BY-3.0 |
| `walk_to_run_w` | 5,2 s |  | ACCAD Female1 C05_WalkToRun | CC-BY-3.0 |
| `walk_turn_around_m` | 10,2 s |  | ACCAD Male1 B15_WalkTurnAround | CC-BY-3.0 |
| `walk_turn_around_w` | 10,6 s |  | ACCAD Female1 B15_WalkTurnAround180 | CC-BY-3.0 |
| `walk_turn_left_m` | 4,3 s |  | CMU 16_17 | CMU |
| `walk_turn_right_m` | 3,4 s |  | CMU 16_19 | CMU |
| `walk_w1` | 4,3 s | ja | Schreiber and Moissenet 2019 2014019 C4 | CC-BY-4.0 |
| `walk_w2` | 4,1 s | ja | Schreiber and Moissenet 2019 2014050 C4 | CC-BY-4.0 |
| `walk_w3` | 3,0 s | ja | Schreiber and Moissenet 2019 2014003 C4 | CC-BY-4.0 |
| `walk_w4` | 4,4 s | ja | Schreiber and Moissenet 2019 2015021 C4 | CC-BY-4.0 |
| `walk_w5` | 4,1 s | ja | Schreiber and Moissenet 2019 2015015 C4 | CC-BY-4.0 |
| `walk_w6` | 4,4 s | ja | Schreiber and Moissenet 2019 2014030 C4 | CC-BY-4.0 |
| `zombie_walk` | 1,4 s | ja | Quaternius UAL2 Zombie_Walk_Fwd_Loop | CC0-1.0 |

## Gangarten nach Mensch und Tempo

| Name | Dauer | Schleife | Quelle | Lizenz |
|---|---|---|---|---|
| `walk_m1_brisk` | 2,9 s | ja | Schreiber and Moissenet 2019 2014034 C5 | CC-BY-4.0 |
| `walk_m1_easy` | 3,7 s | ja | Schreiber and Moissenet 2019 2014034 C3 | CC-BY-4.0 |
| `walk_m1_slow` | 7,3 s | ja | Schreiber and Moissenet 2019 2014034 C2 | CC-BY-4.0 |
| `walk_m2_brisk` | 0,8 s | ja | Schreiber and Moissenet 2019 2015002 C5 | CC-BY-4.0 |
| `walk_m2_easy` | 4,9 s | ja | Schreiber and Moissenet 2019 2015002 C3 | CC-BY-4.0 |
| `walk_m2_slow` | 7,1 s | ja | Schreiber and Moissenet 2019 2015002 C2 | CC-BY-4.0 |
| `walk_m3_brisk` | 2,7 s | ja | Schreiber and Moissenet 2019 2014052 C5 | CC-BY-4.0 |
| `walk_m3_easy` | 3,6 s | ja | Schreiber and Moissenet 2019 2014052 C3 | CC-BY-4.0 |
| `walk_m3_slow` | 5,0 s | ja | Schreiber and Moissenet 2019 2014052 C2 | CC-BY-4.0 |
| `walk_m4_brisk` | 4,2 s | ja | Schreiber and Moissenet 2019 2014024 C5 | CC-BY-4.0 |
| `walk_m4_easy` | 4,9 s | ja | Schreiber and Moissenet 2019 2014024 C3 | CC-BY-4.0 |
| `walk_m4_slow` | 6,8 s | ja | Schreiber and Moissenet 2019 2014024 C2 | CC-BY-4.0 |
| `walk_m5_brisk` | 4,0 s | ja | Schreiber and Moissenet 2019 2014006 C5 | CC-BY-4.0 |
| `walk_m5_easy` | 5,0 s | ja | Schreiber and Moissenet 2019 2014006 C3 | CC-BY-4.0 |
| `walk_m5_slow` | 7,0 s | ja | Schreiber and Moissenet 2019 2014006 C2 | CC-BY-4.0 |
| `walk_m6_brisk` | 3,0 s | ja | Schreiber and Moissenet 2019 2015041 C5 | CC-BY-4.0 |
| `walk_m6_easy` | 4,4 s | ja | Schreiber and Moissenet 2019 2015041 C3 | CC-BY-4.0 |
| `walk_m6_slow` | 6,7 s | ja | Schreiber and Moissenet 2019 2015041 C2 | CC-BY-4.0 |
| `walk_m7_brisk` | 4,0 s | ja | Schreiber and Moissenet 2019 2014009 C5 | CC-BY-4.0 |
| `walk_m7_easy` | 5,5 s | ja | Schreiber and Moissenet 2019 2014009 C3 | CC-BY-4.0 |
| `walk_m7_slow` | 6,8 s | ja | Schreiber and Moissenet 2019 2014009 C2 | CC-BY-4.0 |
| `walk_m8_brisk` | 4,2 s | ja | Schreiber and Moissenet 2019 2015042 C5 | CC-BY-4.0 |
| `walk_m8_easy` | 4,9 s | ja | Schreiber and Moissenet 2019 2015042 C3 | CC-BY-4.0 |
| `walk_m8_slow` | 6,8 s | ja | Schreiber and Moissenet 2019 2015042 C2 | CC-BY-4.0 |
| `walk_w1_brisk` | 3,5 s | ja | Schreiber and Moissenet 2019 2014019 C5 | CC-BY-4.0 |
| `walk_w1_easy` | 4,7 s | ja | Schreiber and Moissenet 2019 2014019 C3 | CC-BY-4.0 |
| `walk_w1_slow` | 6,5 s | ja | Schreiber and Moissenet 2019 2014019 C2 | CC-BY-4.0 |
| `walk_w2_brisk` | 3,5 s | ja | Schreiber and Moissenet 2019 2014050 C5 | CC-BY-4.0 |
| `walk_w2_easy` | 4,7 s | ja | Schreiber and Moissenet 2019 2014050 C3 | CC-BY-4.0 |
| `walk_w2_slow` | 6,6 s | ja | Schreiber and Moissenet 2019 2014050 C2 | CC-BY-4.0 |
| `walk_w3_brisk` | 3,2 s | ja | Schreiber and Moissenet 2019 2014003 C5 | CC-BY-4.0 |
| `walk_w3_easy` | 3,6 s | ja | Schreiber and Moissenet 2019 2014003 C3 | CC-BY-4.0 |
| `walk_w3_slow` | 6,7 s | ja | Schreiber and Moissenet 2019 2014003 C2 | CC-BY-4.0 |
| `walk_w4_brisk` | 3,6 s | ja | Schreiber and Moissenet 2019 2015021 C5 | CC-BY-4.0 |
| `walk_w4_easy` | 4,6 s | ja | Schreiber and Moissenet 2019 2015021 C3 | CC-BY-4.0 |
| `walk_w4_slow` | 6,8 s | ja | Schreiber and Moissenet 2019 2015021 C2 | CC-BY-4.0 |
| `walk_w5_brisk` | 3,5 s | ja | Schreiber and Moissenet 2019 2015015 C5 | CC-BY-4.0 |
| `walk_w5_easy` | 4,9 s | ja | Schreiber and Moissenet 2019 2015015 C3 | CC-BY-4.0 |
| `walk_w5_slow` | 6,9 s | ja | Schreiber and Moissenet 2019 2015015 C2 | CC-BY-4.0 |
| `walk_w6_brisk` | 1,9 s | ja | Schreiber and Moissenet 2019 2014030 C5 | CC-BY-4.0 |
| `walk_w6_easy` | 4,5 s | ja | Schreiber and Moissenet 2019 2014030 C3 | CC-BY-4.0 |
| `walk_w6_slow` | 3,2 s | ja | Schreiber and Moissenet 2019 2014030 C2 | CC-BY-4.0 |

## Laufen

| Name | Dauer | Schleife | Quelle | Lizenz |
|---|---|---|---|---|
| `jog_m` | 0,8 s | ja | CMU 16_35 | CMU |
| `jog_m2` | 0,8 s | ja | CMU 35_17 | CMU |
| `run_back_w` | 0,7 s | ja | ACCAD Female1 C07_RunBackwards | CC-BY-3.0 |
| `run_fast_m` | 0,7 s | ja | CMU 16_45 | CMU |
| `run_hurt_m` | 0,7 s | ja | Rocketbox m_run_injured | MIT |
| `run_hurt_w` | 0,8 s | ja | Rocketbox f_run_injured | MIT |
| `run_jump_m` | 3,5 s |  | ACCAD Male1 C20_Run2Jump2Walk | CC-BY-3.0 |
| `run_m` | 0,8 s | ja | CMU 35_20 | CMU |
| `run_m2` | 0,8 s | ja | CMU 09_05 | CMU |
| `run_turn_around_m` | 3,4 s |  | ACCAD Male1 C17_RunTurnAround | CC-BY-3.0 |
| `run_turn_left_m` | 1,3 s |  | CMU 16_41 | CMU |
| `run_turn_right_m` | 1,8 s |  | CMU 16_43 | CMU |
| `skip_w` | 4,5 s |  | ACCAD Female1 A13_Skipping | CC-BY-3.0 |
| `sprint` | 0,7 s | ja | CMU 16_46 | CMU |
| `sprint2` | 0,6 s | ja | Rocketbox m_run_fast_01 | MIT |
| `start_run_m` | 2,8 s |  | CMU 104_06 | CMU |
| `start_sprint_m` | 2,5 s |  | CMU 104_53 | CMU |
| `stop_run_m` | 2,9 s |  | CMU 104_09 | CMU |
| `stop_sprint_m` | 3,1 s |  | CMU 104_56 | CMU |

## Greifen

| Name | Dauer | Schleife | Quelle | Lizenz |
|---|---|---|---|---|
| `chop` | 1,0 s | ja | Quaternius UAL2 TreeChopping_Loop | CC0-1.0 |
| `eat` | 1,4 s |  | Quaternius UAL2 Consume | CC0-1.0 |
| `harvest` | 2,5 s |  | Quaternius UAL2 Farm_Harvest | CC0-1.0 |
| `lift_box_m` | 5,0 s |  | ACCAD Male1 A6_LiftBox | CC-BY-3.0 |
| `open_chest` | 1,4 s |  | Quaternius UAL2 Chest_Open | CC0-1.0 |
| `pick_up_box_m` | 4,7 s |  | ACCAD Male1 A5_PickUpBox | CC-BY-3.0 |
| `pick_up_box_w` | 6,3 s |  | ACCAD Female1 A05_PickUpBox | CC-BY-3.0 |
| `pick_up_table` | 0,9 s |  | Quaternius UAL1 PickUp_Table | CC0-1.0 |
| `plant` | 2,8 s |  | Quaternius UAL2 Farm_PlantSeed | CC0-1.0 |
| `push` | 2,7 s | ja | Quaternius UAL1 Push_Loop | CC0-1.0 |
| `reach` | 2,0 s |  | Quaternius UAL1 Interact | CC0-1.0 |
| `throw` | 1,4 s |  | Quaternius UAL2 OverhandThrow | CC0-1.0 |
| `water_plants` | 3,8 s |  | Quaternius UAL2 Farm_Watering | CC0-1.0 |

## Am Boden

| Name | Dauer | Schleife | Quelle | Lizenz |
|---|---|---|---|---|
| `crawl` | 10,7 s |  | ACCAD Male1 A11_CrawlForward | CC-BY-3.0 |
| `crouch_m` | 6,0 s |  | ACCAD Male1 A7_Crouch | CC-BY-3.0 |
| `crouch_w` | 5,1 s |  | ACCAD Female1 A07_Crouch | CC-BY-3.0 |
| `get_up` | 1,6 s |  | Quaternius UAL2 LayToIdle | CC0-1.0 |
| `kneel_up` | 2,6 s |  | Kimodo kneelup 3 | free (made with Kimodo) |
| `kneel_work` | 5,2 s |  | Quaternius UAL1 Fixing_Kneeling | CC0-1.0 |
| `lie_down_m` | 6,6 s |  | ACCAD Male1 A8_CrouchToLie | CC-BY-3.0 |
| `lie_down_w` | 6,5 s |  | ACCAD Female1 A08_CrouchToLie | CC-BY-3.0 |
| `rise_m` | 6,5 s |  | ACCAD Male1 A10_LieToCrouch | CC-BY-3.0 |
| `rise_w` | 4,4 s |  | ACCAD Female1 A10_LieToCrouch | CC-BY-3.0 |
| `roll` | 1,5 s |  | Quaternius UAL1 Roll | CC0-1.0 |
| `slide` | 2,0 s | ja | Quaternius UAL2 Slide_Loop | CC0-1.0 |
| `slide_exit` | 0,5 s |  | Quaternius UAL2 Slide_Exit | CC0-1.0 |
| `slide_start` | 0,9 s |  | Quaternius UAL2 Slide_Start | CC0-1.0 |
| `take_cover` | 5,0 s |  | Kimodo take_cover 1 | free (made with Kimodo) |
| `take_cover2` | 5,0 s |  | Kimodo cover_quick 2 | free (made with Kimodo) |

## Kämpfen

| Name | Dauer | Schleife | Quelle | Lizenz |
|---|---|---|---|---|
| `avoid` | 4,6 s |  | CMU 76_03 | CMU |
| `cross` | 1,0 s |  | Quaternius UAL1 Punch_Cross | CC0-1.0 |
| `dodge_back` | 1,9 s |  | Kimodo dodge_back 2 | free (made with Kimodo) |
| `duck` | 2,8 s |  | ACCAD Male2 E21_DuckLeft | CC-BY-3.0 |
| `hook` | 0,5 s |  | Quaternius UAL2 Melee_Hook | CC0-1.0 |
| `jab` | 0,9 s |  | Quaternius UAL1 Punch_Jab | CC0-1.0 |
| `kick_front` | 2,3 s |  | ACCAD Male2 G2_FrontKick | CC-BY-3.0 |
| `kick_round` | 2,6 s |  | ACCAD Male2 G8_RoundhouseLeft | CC-BY-3.0 |
| `pistol_aim` | 0,2 s |  | Quaternius UAL1 Pistol_Aim_Neutral | CC0-1.0 |
| `pistol_aim_down` | 0,2 s |  | Quaternius UAL1 Pistol_Aim_Down | CC0-1.0 |
| `pistol_aim_up` | 0,2 s |  | Quaternius UAL1 Pistol_Aim_Up | CC0-1.0 |
| `pistol_reload` | 1,7 s |  | Quaternius UAL1 Pistol_Reload | CC0-1.0 |
| `pistol_shoot` | 0,7 s |  | Quaternius UAL1 Pistol_Shoot | CC0-1.0 |
| `punch_cross` | 2,5 s |  | ACCAD Male2 E4_CrossRight | CC-BY-3.0 |
| `punch_jab` | 3,4 s |  | ACCAD Male2 E1_JabLeft | CC-BY-3.0 |
| `ready` | 3,0 s |  | ACCAD Male2 D1_StandToReady | CC-BY-3.0 |
| `sword_swing` | 1,6 s |  | Quaternius UAL1 Sword_Attack | CC0-1.0 |
| `zombie_scratch` | 1,8 s |  | Quaternius UAL2 Zombie_Scratch | CC0-1.0 |

## Getroffen, fallen

| Name | Dauer | Schleife | Quelle | Lizenz |
|---|---|---|---|---|
| `fall_back` | 5,0 s |  | Kimodo fall_back 2 | free (made with Kimodo) |
| `fall_back2` | 5,0 s |  | Kimodo fall_back 3 | free (made with Kimodo) |
| `fall_dead` | 2,4 s |  | Quaternius UAL1 Death01 | CC0-1.0 |
| `hit_chest` | 0,4 s |  | Quaternius UAL1 Hit_Chest | CC0-1.0 |
| `hit_head` | 0,5 s |  | Quaternius UAL1 Hit_Head | CC0-1.0 |
| `hit_leg` | 4,5 s |  | Kimodo hitleg_b 2 | free (made with Kimodo) |
| `hit_shoulder` | 3,0 s |  | Kimodo hit_shoulder 1 | free (made with Kimodo) |
| `hit_stagger` | 4,0 s |  | Kimodo hit_stagger 3 | free (made with Kimodo) |
| `knocked_back` | 0,9 s |  | Quaternius UAL2 Hit_Knockback | CC0-1.0 |

## Sonstiges

| Name | Dauer | Schleife | Quelle | Lizenz |
|---|---|---|---|---|
| `bow` | 6,1 s |  | ACCAD Male2 D7_WalkToBow | CC-BY-3.0 |
| `climb_up` | 0,7 s |  | Quaternius UAL2 ClimbUp_1m_RM | CC0-1.0 |
| `dance` | 1,0 s | ja | Quaternius UAL1 Dance_Loop | CC0-1.0 |
| `hop_w` | 6,3 s |  | ACCAD Female1 B17_WalkToHopToWalk1 | CC-BY-3.0 |
| `jump_air` | 2,5 s | ja | Quaternius UAL1 Jump_Loop | CC0-1.0 |
| `jump_land` | 1,3 s |  | Quaternius UAL1 Jump_Land | CC0-1.0 |
| `jump_start` | 1,4 s |  | Quaternius UAL1 Jump_Start | CC0-1.0 |
| `ladder` | 10,4 s |  | CMU 14_33 | CMU |
| `ladder2` | 11,3 s |  | CMU 14_35 | CMU |
| `swim` | 1,4 s | ja | Quaternius UAL1 Swim_Fwd_Loop | CC0-1.0 |
| `swing_arms` | 5,8 s |  | ACCAD Male1 A3_SwingArms | CC-BY-3.0 |
| `tread_water` | 3,4 s | ja | Quaternius UAL1 Swim_Idle_Loop | CC0-1.0 |
| `victory` | 13,2 s |  | ACCAD Male2 D9_Victory1 | CC-BY-3.0 |

## Frühere Namen

Alte Szenen laufen weiter:

| Alt | Jetzt |
|---|---|
| `gestures_w` | `talk_excited_w` |
| `idle` | `stand_m` |
| `jog` | `jog_m` |
| `look_around_m2` | `look_around2_m` |
| `nod` | `agree_m` |
| `phone` | `phone_w` |
| `run_stop_m2` | `stop_run_m` |
| `run_stop_w` | `stop_run_m` |
| `run_w` | `jog_m2` |
| `shake_head` | `disagree_m` |
| `sit` | `sit_m` |
| `sit_down` | `sit_down_m` |
| `sit_talk` | `sit_talk_m` |
| `stand_m2` | `stand3_m` |
| `stand_up` | `stand_up_m` |
| `stop_walk_w` | `stop_walk_m` |
| `sway_m` | `stand2_m` |
| `sway_w` | `stand2_w` |
| `talk` | `talk_m` |
| `walk_easy` | `walk_w2` |
| `walk_formal` | `walk_m3` |
| `walk_m` | `walk_m1` |
| `walk_turn_left_m2` | `walk_turn_left_m` |
| `walk_turn_left_w` | `walk_turn_left_m` |
| `walk_turn_right_w` | `walk_turn_right_m` |
| `walk_w` | `walk_w1` |
