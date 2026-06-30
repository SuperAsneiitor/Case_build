import sys
import filecmp
import subprocess
import sys
import os


# 主函数
def main():
    #print(sys.argv[0] + ' ' + sys.argv[1] + ' ' + sys.argv[2])

    # 1.将bin文件转成mem文件
    cmd = r'python3 ../tools/BinToMem_CLI.py' + ' ' + sys.argv[1] + ' ' + sys.argv[2]
    f = os.popen(cmd)
    f.close()

    # 2.编译rtl文件
    cmd = r'python3 compile_rtl.py' + r' ..'
    f = os.popen(cmd)
    f.close()

    # 3.运行（同时保存log以便与后仿对比）
    vvp_cmd = [r'vvp']
    vvp_cmd.append(r'out.vvp')
    with open('vvp_pre.log', 'w') as log_f:
        process = subprocess.Popen(vvp_cmd, stdout=log_f, stderr=subprocess.STDOUT)
        try:
            process.wait(timeout=20)
        except subprocess.TimeoutExpired:
            print('!!!Fail, vvp exec timeout!!!')


if __name__ == '__main__':
    sys.exit(main())
