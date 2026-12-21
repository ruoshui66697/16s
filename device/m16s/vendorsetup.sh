# 让 lunch（选编译目标）能列出我们自己的板子
# 样板里原来是 kvim2-eng / kvim2-user / kvim2-userdebug
# 换成 m16s 后，流程文件里那个填空就能填 m16s-userdebug
add_lunch_combo m16s-eng
add_lunch_combo m16s-user
add_lunch_combo m16s-userdebug
